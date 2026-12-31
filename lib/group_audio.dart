import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;

import 'session.dart';
import 'telegram.dart';
import 'power_mode.dart' show device68;

// Only audio is negotiated. No SDP, ICE credentials or invitation is persisted.
class ConferenceSdp {
  final List<String> lines;
  ConferenceSdp(String sdp) : lines = sdp.split(RegExp(r'\r?\n')) {
    if (lines.any((l) => l.startsWith('m=') && !l.startsWith('m=audio '))) {
      throw const FormatException();
    }
  }
  String first(String prefix) =>
      lines.firstWhere((l) => l.startsWith(prefix)).substring(prefix.length);
  int? get localSource => int.tryParse(
    lines
            .where((v) => v.startsWith('a=ssrc:'))
            .firstOrNull
            ?.split(' ')
            .first
            .substring(7) ??
        '',
  );
  Json join(int source) {
    final fp = first('a=fingerprint:').split(' ');
    return {
      'ufrag': first('a=ice-ufrag:'),
      'pwd': first('a=ice-pwd:'),
      'fingerprints': [
        {'hash': fp[0], 'fingerprint': fp[1], 'setup': 'active'},
      ],
      'ssrc': source.toSigned(32),
    };
  }

  String answer(Json transport, List<int> sources, int version) {
    String field(Object? v) {
      if (v == null || !RegExp(r'^[a-zA-Z0-9+:/_.=-]+$').hasMatch('$v')) {
        throw const FormatException();
      }
      return '$v';
    }

    final mids = [
      for (final line in lines)
        if (line.startsWith('a=mid:')) field(line.substring(6)),
    ];
    final fp = (transport['fingerprints'] as List).firstWhere(
      (f) => f['hash'] == 'sha-256',
    );
    final codec = lines.firstWhere(
      (l) => l.toLowerCase().endsWith(' opus/48000/2'),
    );
    final pt = field(codec.split(' ').first.split(':').last);
    if (mids.length != sources.length + 1 ||
        transport['candidates'] is! List ||
        transport['candidates'].isEmpty) {
      throw const FormatException();
    }
    final setup = fp['setup'] == 'active' ? 'active' : 'passive';
    final attrs = <String>[
      'a=ice-ufrag:${field(transport['ufrag'])}',
      'a=ice-pwd:${field(transport['pwd'])}',
      'a=fingerprint:sha-256 ${field(fp['fingerprint'])}',
      'a=setup:$setup',
      for (final c in transport['candidates'])
        if (c['protocol']?.toString().toLowerCase() == 'udp')
          'a=candidate:${field(c['foundation'])} 1 udp ${field(c['priority'])} ${field(c['ip'])} ${field(c['port'])} typ ${field(c['type'])}',
    ];
    if (attrs.length == 4) throw const FormatException();
    return [
      'v=0',
      'o=- 12345001 $version IN IP4 0.0.0.0',
      's=-',
      't=0 0',
      'a=ice-lite',
      'a=group:BUNDLE ${mids.join(' ')}',
      'a=msid-semantic: WMS *',
      for (final (i, mid) in mids.indexed) ...[
        'm=audio 9 UDP/TLS/RTP/SAVPF $pt',
        'c=IN IP4 0.0.0.0',
        'a=mid:$mid',
        'a=rtcp-mux',
        ...attrs,
        codec,
        'a=fmtp:$pt minptime=10;useinbandfec=1',
        ...lines
            .where(
              (l) =>
                  l.startsWith('a=extmap:') &&
                  l.endsWith('urn:ietf:params:rtp-hdrext:ssrc-audio-level'),
            )
            .toSet(),
        if (i == 0)
          'a=recvonly'
        else if (sources[i - 1] == 0)
          'a=inactive'
        else ...[
          'a=sendonly',
          'a=msid:stream${sources[i - 1]} track${sources[i - 1]}',
          'a=ssrc:${sources[i - 1]} cname:voice${sources[i - 1]}',
          'a=ssrc:${sources[i - 1]} msid:stream${sources[i - 1]} track${sources[i - 1]}',
        ],
      ],
      '',
    ].join('\r\n');
  }
}

class GroupAudio extends ChangeNotifier {
  static final active = ValueNotifier<GroupAudio?>(null);
  final Session session;
  final int id;
  final Json chat;
  final members = <String, Json>{};
  final speaking = <int>{};
  final slots = <int>[];
  final randomSource = Random.secure().nextInt(0x7ffffffe) + 1;
  bool minimized = false;
  void minimize(bool value) {
    if (closing) return;
    minimized = value;
    notifyListeners();
  }

  bool blockedByAdmin = false;
  bool connected = false,
      closing = false,
      muted = true,
      joined = false,
      ready = false,
      changing = false;
  bool negotiating = false, dirty = false, sampling = false;
  int version = 0, local = 0;
  Json? transport;
  rtc.RTCPeerConnection? connection;
  rtc.MediaStream? stream;
  rtc.RTCRtpTransceiver? sender;
  Timer? pulse, debounce, deadline;
  StreamSubscription<Json>? events;
  GroupAudio(this.session, this.chat, this.id);
  Future<Json> invoke(String name, [Json values = const {}]) => session.api
      .call(name, {'group_call_id': id, ...values})
      .timeout(const Duration(seconds: 15));
  void check() {
    if (closing || !session.ready) throw StateError('inactive');
  }

  void update(Json u) {
    if (closing) return;
    if (u['@type'] == 'updateGroupCall' && u['group_call']['id'] == id) {
      final c = u['group_call'];
      if (c['is_active'] != true ||
          c['need_rejoin'] == true ||
          (ready && c['is_joined'] == false)) {
        leave();
        return;
      }
      if (ready && c['loaded_all_participants'] == false && !loading) more();
    }
    if (u['@type'] != 'updateGroupCallParticipant' ||
        u['group_call_id'] != id) {
      return;
    }
    final p = u['participant'] as Json;
    final key = p['participant_id'].toString();
    if (p['order'] == '') {
      members.remove(key);
    } else {
      members[key] = p;
    }
    if (p['is_current_user'] == true) {
      blockedByAdmin =
          p['is_muted_for_all_users'] == true && p['can_unmute_self'] == false;
      if (p['is_muted_for_all_users'] == true && !muted) {
        muteLocal().ignore();
      }
    }
    notifyListeners();
    debounce?.cancel();
    debounce = Timer(
      const Duration(milliseconds: 220),
      () => negotiate().catchError((Object _) => leave()),
    );
  }

  bool loading = false;
  Future<void> more() async {
    if (loading || closing) return;
    loading = true;
    try {
      await invoke('loadGroupCallParticipants', {'limit': 100});
    } catch (_) {
    } finally {
      loading = false;
    }
  }

  Future<void> output(int target) async {
    check();
    if (target == 2) {
      if (Platform.isAndroid &&
          await device68.invokeMethod<bool>('groupBluetooth') != true) {
        throw StateError('Bluetooth permission denied');
      }
      check();
      await rtc.Helper.setSpeakerphoneOnButPreferBluetooth();
    } else {
      await rtc.Helper.setSpeakerphoneOn(target == 1);
    }
  }

  Future<void> foreground(bool mic) async {
    if (Platform.isAndroid) await device68.invokeMethod('group', mic);
    if (Platform.isIOS) {
      await rtc.Helper.setAppleAudioIOMode(
        mic
            ? rtc.AppleAudioIOMode.localAndRemote
            : rtc.AppleAudioIOMode.remoteOnly,
      );
      await rtc.Helper.ensureAudioSession();
    }
  }

  Future<rtc.MediaStream> capture() async {
    final result = await rtc.navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': false,
    });
    if (closing || result.getAudioTracks().isEmpty) {
      for (final track in result.getTracks()) {
        await track.stop();
      }
      await result.dispose();
      throw StateError('mic unavailable');
    }
    // No captured samples may leave before Telegram accepts the speaking mode.
    for (final track in result.getAudioTracks()) {
      track.enabled = false;
    }
    stream = result;
    return result;
  }

  Future<void> start(bool talk) async {
    if (active.value != null) throw StateError('busy');
    check();
    active.value = this;
    try {
      events = session.updates.listen(update);
      session.addListener(account);
      final pc = await rtc.createPeerConnection({
        'iceServers': [],
        'sdpSemantics': 'unified-plan',
        'bundlePolicy': 'max-bundle',
      });
      if (closing) {
        await pc.dispose();
        return;
      }
      connection = pc;
      pc.onTrack = (event) {
        if (!closing && event.track.kind == 'audio') {
          event.track.enabled = true;
        }
      };
      pc.onConnectionState = (state) {
        if (closing) return;
        if (state == rtc.RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          leave();
          return;
        }
        connected =
            state == rtc.RTCPeerConnectionState.RTCPeerConnectionStateConnected;
        if (connected) {
          deadline?.cancel();
        } else if (ready) {
          deadline?.cancel();
          deadline = Timer(const Duration(seconds: 20), leave);
        }
        notifyListeners();
      };
      final track = talk ? (await capture()).getAudioTracks().first : null;
      check();
      await foreground(talk);
      check();
      muted = true;
      final mode = rtc.RTCRtpTransceiverInit(
        direction: rtc.TransceiverDirection.SendOnly,
      );
      sender = track == null
          ? await pc.addTransceiver(
              kind: rtc.RTCRtpMediaType.RTCRtpMediaTypeAudio,
              init: mode,
            )
          : await pc.addTransceiver(track: track, init: mode);
      check();
      final offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      final description = ConferenceSdp(offer.sdp!);
      local = description.localSource ?? randomSource;
      if (talk && description.localSource == null) {
        throw const FormatException();
      }
      check();
      joined = true;
      final r = await invoke('joinVideoChat', {
        'participant_id': null,
        'invite_hash': '',
        'join_parameters': {
          '@type': 'groupCallJoinParameters',
          'audio_source_id': local.toSigned(32),
          'payload': jsonEncode(description.join(local)),
          'is_muted': !talk,
          'is_my_video_enabled': false,
        },
      });
      check();
      transport = jsonDecode(r['text'])['transport'] as Json;
      await pc.setRemoteDescription(
        rtc.RTCSessionDescription(
          description.answer(transport!, [], ++version),
          'answer',
        ),
      );
      check();
      if (track != null) {
        if (blockedByAdmin) {
          await muteLocal();
        } else {
          track.enabled = true;
          muted = false;
        }
      }
      ready = true;
      notifyListeners();
      if (!connected) deadline = Timer(const Duration(seconds: 20), leave);
      await more();
      check();
      await negotiate();
      check();
      pulse = Timer.periodic(const Duration(milliseconds: 650), (_) => stats());
    } catch (_) {
      await leave();
      rethrow;
    }
  }

  void account() {
    if (!session.ready) leave();
  }

  Future<void> negotiate() async {
    if (!ready || closing) return;
    if (negotiating) {
      dirty = true;
      return;
    }
    negotiating = true;
    try {
      final pc = connection!;
      final next =
          {
              for (final p in members.values)
                if (p['is_current_user'] != true &&
                    p['is_muted_for_current_user'] != true &&
                    p['audio_source_id'] is int)
                  (p['audio_source_id'] as int).toUnsigned(32),
            }
            ..remove(0)
            ..remove(local);
      if (setEquals(next, slots.where((n) => n != 0).toSet())) return;
      for (var i = 0; i < slots.length; i++) {
        if (!next.contains(slots[i])) slots[i] = 0;
      }
      for (final src in next.difference(slots.toSet())) {
        final free = slots.indexOf(0);
        if (free >= 0) {
          slots[free] = src;
        } else {
          check();
          await pc.addTransceiver(
            kind: rtc.RTCRtpMediaType.RTCRtpMediaTypeAudio,
            init: rtc.RTCRtpTransceiverInit(
              direction: rtc.TransceiverDirection.RecvOnly,
            ),
          );
          slots.add(src);
        }
      }
      check();
      final offer = await pc.createOffer();
      await pc.setLocalDescription(offer);
      check();
      await pc.setRemoteDescription(
        rtc.RTCSessionDescription(
          ConferenceSdp(offer.sdp!).answer(transport!, slots, ++version),
          'answer',
        ),
      );
    } finally {
      negotiating = false;
      if (dirty && !closing) {
        dirty = false;
        await negotiate();
      }
    }
  }

  Future<void> stats() async {
    if (sampling || !connected || closing) return;
    sampling = true;
    try {
      final next = <int>{};
      for (final r in await connection!.getStats()) {
        if ((double.tryParse('${r.values['audioLevel']}') ?? 0) < .025) {
          continue;
        }
        if (r.type == 'inbound-rtp') {
          final id = int.tryParse('${r.values['ssrc']}');
          if (id != null) next.add(id.toUnsigned(32));
        }
        if (r.type == 'media-source' && !muted) next.add(local);
      }
      if (closing || setEquals(next, speaking)) return;
      for (final source in {...speaking, ...next}) {
        if (next.contains(source) != speaking.contains(source)) {
          invoke('setGroupCallParticipantIsSpeaking', {
            'audio_source': source.toSigned(32),
            'is_speaking': next.contains(source),
          }).ignore();
        }
      }
      speaking
        ..clear()
        ..addAll(next);
      notifyListeners();
    } catch (_) {
    } finally {
      sampling = false;
    }
  }

  Future<void> muteLocal() async {
    final current = stream;
    stream = null;
    muted = true;
    for (final t in current?.getTracks() ?? <rtc.MediaStreamTrack>[]) {
      t.enabled = false;
      t.stop().ignore();
    }
    notifyListeners();
    await sender?.sender.replaceTrack(null).catchError((Object _) {});
    await current?.dispose();
    if (!closing) await foreground(false);
  }

  Future<void> speak(bool enabled) async {
    if (changing || closing || !ready || enabled == !muted) return;
    changing = true;
    notifyListeners();
    try {
      if (!enabled) await muteLocal();
      if (enabled && blockedByAdmin) throw StateError('muted');
      if (enabled && local == randomSource) {
        await leave();
        await GroupAudio(session, chat, id).start(true);
        return;
      }
      final target = members.values
          .where((e) => e['is_current_user'] == true)
          .firstOrNull;
      if (enabled && target?['can_unmute_self'] == false) {
        throw StateError('muted');
      }
      final track = enabled ? (await capture()).getAudioTracks().first : null;
      check();
      if (enabled) {
        await foreground(true);
        check();
        if (blockedByAdmin) throw StateError('muted');
      }
      await invoke('toggleGroupCallParticipantIsMuted', {
        'participant_id': target?['participant_id'] ?? user(session.me!['id']),
        'is_muted': !enabled,
      });
      check();
      if (track != null) {
        await sender!.sender.replaceTrack(track);
        check();
        if (blockedByAdmin) throw StateError('muted');
        track.enabled = true;
        muted = false;
      }
    } catch (_) {
      await muteLocal();
      if (!closing && enabled && joined) {
        await invoke('toggleGroupCallParticipantIsMuted', {
          'participant_id': user(session.me!['id']),
          'is_muted': true,
        }).then<void>((_) {}).catchError((Object _) {});
      }
      rethrow;
    } finally {
      changing = false;
      notifyListeners();
    }
  }

  Future<void> leave() async {
    if (closing) return;
    closing = true;
    connected = false;
    final mute = muteLocal();
    pulse?.cancel();
    debounce?.cancel();
    deadline?.cancel();
    events?.cancel();
    session.removeListener(account);
    final departure = joined ? invoke('leaveGroupCall') : null;
    departure?.ignore();
    try {
      await mute;
    } catch (_) {}
    try {
      await connection?.close();
      await connection?.dispose();
    } catch (_) {}
    if (Platform.isAndroid) {
      await device68
          .invokeMethod<void>('group', null)
          .catchError((Object _) {});
    }
    if (Platform.isIOS) {
      await rtc.Helper.setAppleAudioIOMode(rtc.AppleAudioIOMode.none)
          .catchError((Object _) {});
    }
    if (departure != null) {
      try {
        await departure.timeout(const Duration(seconds: 3));
      } catch (_) {}
    }
    if (active.value == this) active.value = null;
  }
}
