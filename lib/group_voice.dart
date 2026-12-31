import 'group_audio.dart';
import 'alerts.dart' show alertNav;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'session.dart';
import 'telegram.dart';
import 'glass.dart';
import 'main.dart' show confirm;

bool voiceGroup(Json chat) =>
    const {
      'chatTypeBasicGroup',
      'chatTypeSupergroup',
    }.contains(chat['type']?['@type']) &&
    chat['type']?['is_channel'] != true;
int voiceId(Json chat) =>
    voiceGroup(chat) ? (chat['video_chat']?['group_call_id'] ?? 0) : 0;
String voiceLabel(Json chat) =>
    voiceId(chat) == 0 ? 'Sprachchat starten' : 'Sprachchat öffnen';

Future<void> openVoice(BuildContext c, Session s, Json chat) async {
  if (!voiceGroup(chat) || !s.initialized) return;
  var id = voiceId(chat);
  if (id == 0) {
    if (!await confirm(c, 'Sprachchat in „${chat['title']}“ starten?') ||
        !c.mounted ||
        !s.initialized) {
      return;
    }
    try {
      id = voiceId(s.chats[chat['id']] ?? chat);
      if (id == 0) {
        final created = await s.api
            .call('createVideoChat', {
              'chat_id': chat['id'],
              'title': '',
              'start_date': 0,
              'is_rtmp_stream': false,
            })
            .timeout(const Duration(seconds: 15));
        id = created['id'];
      }
    } catch (_) {
      if (c.mounted) {
        ScaffoldMessenger.of(c).showSnackBar(
          const SnackBar(
            content: Text(
              'Telegram konnte den Sprachchat nicht starten. Gruppenrechte und Verbindung prüfen.',
            ),
          ),
        );
      }
      return;
    }
  }
  if (c.mounted && s.initialized) {
    await Navigator.of(c)
        .push(MaterialPageRoute<void>(builder: (_) => GroupVoice(s, chat, id)));
  }
}

class VoiceBanner extends StatefulWidget {
  final Session s;
  final Json chat;
  final int id;
  const VoiceBanner(this.s, this.chat, this.id, {super.key});
  @override
  State<VoiceBanner> createState() => _Banner();
}

class _Banner extends State<VoiceBanner> {
  Json? call;
  StreamSubscription<Json>? sub;
  @override
  void initState() {
    super.initState();
    sub = widget.s.updates.listen((u) {
      if (u['@type'] == 'updateGroupCall' &&
          u['group_call']['id'] == widget.id &&
          mounted) {
        setState(() => call = u['group_call']);
      }
    });
    widget.s.api.call('getGroupCall', {'group_call_id': widget.id}).then((r) {
      if (mounted && call == null) setState(() => call = r);
    }).ignore();
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = call;
    if (data == null ||
        data['is_active'] != true ||
        data['is_rtmp_stream'] == true ||
        (data['scheduled_start_date'] ?? 0) > 0) {
      return const SizedBox.shrink();
    }
    return Glass(
      ListTile(
        dense: true,
        leading: const Icon(Icons.graphic_eq),
        title: Text("Sprachchat · ${data['participant_count']} Teilnehmer"),
        trailing: TextButton(
          onPressed: () => openVoice(context, widget.s, widget.chat),
          child: const Text('Beitreten'),
        ),
      ),
    );
  }
}

class GroupVoice extends StatefulWidget {
  final Session s;
  final Json chat;
  final int id;
  const GroupVoice(this.s, this.chat, this.id, {super.key});
  @override
  State<GroupVoice> createState() => _Voice();
}

class _Voice extends State<GroupVoice> {
  Json? call;
  bool busy = false;
  String? error;
  final members = <String, Json>{};
  StreamSubscription<Json>? sub;
  Session get s => widget.s;
  Future<Json> invoke(String method, [Json args = const {}]) => s.api
      .call(method, {'group_call_id': widget.id, ...args})
      .timeout(const Duration(seconds: 12));
  @override
  void initState() {
    super.initState();
    GroupAudio.active.addListener(onVoice);
    final current = GroupAudio.active.value;
    if (current != null && current.session == s && current.id == widget.id) {
      members.addAll(current.members);
      scheduleMicrotask(() {
        if (mounted) current.minimize(false);
      });
    }
    sub = s.updates.listen((u) {
      if (!mounted) return;
      if (u['@type'] == 'updateGroupCall' &&
          u['group_call']['id'] == widget.id) {
        setState(() => call = u['group_call']);
      }
      if (u['@type'] == 'updateGroupCallParticipant' &&
          u['group_call_id'] == widget.id) {
        final p = u['participant'] as Json;
        setState(() {
          final id = p['participant_id'].toString();
          if (p['order'] == '') {
            members.remove(id);
          } else {
            members[id] = p;
          }
        });
      }
    });
    refresh();
  }

  void onVoice() {
    if (!mounted) return;
    setState(() {
      if (GroupAudio.active.value == null) members.clear();
    });
    refresh();
  }

  Future<void> refresh() async {
    try {
      final info = await invoke('getGroupCall');
      if (!mounted) return;
      setState(() {
        call = info;
        error = null;
      });
      if (info['is_joined'] == true) {
        invoke('loadGroupCallParticipants', {'limit': 100}).ignore();
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Sprachchat nicht abrufbar.');
    }
  }

  @override
  void dispose() {
    GroupAudio.active.removeListener(onVoice);
    final current = GroupAudio.active.value;
    if (current != null && current.session == s && current.id == widget.id) {
      scheduleMicrotask(() => current.minimize(true));
    }
    sub?.cancel();
    super.dispose();
  }

  Future<void> perform(Future<void> Function() task) async {
    if (busy || !s.ready) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task();
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Telegram konnte die Aktion nicht ausführen. Bitte Gruppenrechte und Verbindung prüfen.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> join() async {
    try {
      final link = await invoke('getVideoChatInviteLink', {
        'can_self_unmute': false,
      });
      final uri = Uri.parse(link['url']);
      if (uri.scheme == 'https' &&
          uri.host == 't.me' &&
          uri.userInfo.isEmpty &&
          await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
    if (mounted) {
      setState(
        () => error = 'Öffne in der offiziellen Telegram-App dieselbe Gruppe und tippe dort auf den Sprachchat. Telegram bietet für diese Gruppe keinen direkt nutzbaren Link an.',
      );
    }
  }

  @override
  Widget build(BuildContext c) {
    final current = GroupAudio.active.value;
    final audio =
        current != null && current.session == s && current.id == widget.id
        ? current
        : null;
    final active = call?['is_active'] == true;
    final admin = call?['can_be_managed'] == true;
    final recent = <Json>[
      for (final v in call?['recent_speakers'] ?? [])
        if (v['participant_id'] != null) v,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Sprachchat')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          ListTile(
            title: Text(widget.chat['title']),
            subtitle: Text(
              call == null
                  ? ''
                  : active
                  ? "${call!['participant_count']} Teilnehmer"
                  : 'Beendet',
            ),
          ),
          if (call == null && error == null) const LinearProgressIndicator(),
          if (error != null) Text(error!),
          if (active) ...[
            if (audio == null) ...[
              if (current == null)
                for (final talk in [false, true])
                  Glass(
                    ListTile(
                      leading: Icon(talk ? Icons.mic : Icons.headphones),
                      title: Text(talk ? 'Mitsprechen' : 'Nur zuhören'),
                      subtitle: Text(
                        talk ? 'Mikrofon einschalten' : 'Mikrofon bleibt aus',
                      ),
                      onTap: busy
                          ? null
                          : () => perform(
                              () => GroupAudio(
                                s,
                                widget.chat,
                                widget.id,
                              ).start(talk),
                            ),
                    ),
                  )
              else
                const ListTile(
                  title: Text('Beende zuerst den anderen Sprachchat.'),
                ),
              TextButton(
                onPressed: busy ? null : () => perform(join),
                child: const Text('In Telegram öffnen'),
              ),
            ] else
              ListenableBuilder(
                listenable: audio,
                builder: (_, _) => Glass(
                  Column(
                    children: [
                      ListTile(
                        title: Text(
                          audio.closing
                              ? 'Wird beendet'
                              : !audio.connected
                              ? 'Verbindung wird aufgebaut …'
                              : audio.muted
                              ? 'Nur zuhören'
                              : 'Mikrofon aktiv',
                        ),
                        leading: Icon(audio.muted ? Icons.mic_off : Icons.mic),
                        trailing: IconButton(
                          tooltip: 'Minimieren',
                          icon: const Icon(Icons.expand_more),
                          onPressed: () => Navigator.pop(c),
                        ),
                      ),
                      Wrap(
                        children: [
                          TextButton(
                            onPressed:
                                !audio.ready ||
                                    audio.changing ||
                                    (audio.muted && audio.blockedByAdmin) ||
                                    busy ||
                                    audio.closing
                                ? null
                                : () => perform(() => audio.speak(audio.muted)),
                            child: Text(
                              audio.muted ? 'Mitsprechen' : 'Nur zuhören',
                            ),
                          ),
                          PopupMenuButton<int>(
                            tooltip: 'Audioausgabe',
                            icon: const Icon(Icons.volume_up),
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 0, child: Text('Ohrhörer')),
                              PopupMenuItem(
                                value: 1,
                                child: Text('Lautsprecher'),
                              ),
                              PopupMenuItem(
                                value: 2,
                                child: Text('Bluetooth bevorzugen'),
                              ),
                            ],
                            onSelected: (v) => perform(() => audio.output(v)),
                          ),
                          TextButton(
                            onPressed: audio.closing
                                ? null
                                : () => perform(audio.leave),
                            child: const Text('Verlassen'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            if (members.isEmpty && recent.isNotEmpty)
              const ListTile(title: Text('Zuletzt gesprochen')),
            for (final p in members.isEmpty ? recent : members.values)
              ListenableBuilder(
                listenable: Listenable.merge([s, audio]),
                builder: (ctx, _) {
                  final who = s.sender(p['participant_id']);
                  final speaking =
                      p['is_speaking'] == true ||
                      (audio?.speaking.contains(
                            (p['audio_source_id'] as int?)?.toUnsigned(32),
                          ) ??
                          false);
                  final muted = p['is_muted_for_all_users'] == true;
                  return ListTile(
                    leading: Avatar(s, who),
                    title: Text(display(who)),
                    selected: speaking,
                    subtitle: speaking
                        ? const Text('Spricht')
                        : muted
                        ? const Text('Hört zu')
                        : null,
                    trailing:
                        admin &&
                            p[muted
                                    ? 'can_be_unmuted_for_all_users'
                                    : 'can_be_muted_for_all_users'] ==
                                true
                        ? IconButton(
                            icon: Icon(muted ? Icons.mic : Icons.mic_off),
                            onPressed: busy
                                ? null
                                : () => perform(() async {
                                    await invoke(
                                      'toggleGroupCallParticipantIsMuted',
                                      {
                                        'participant_id': p['participant_id'],
                                        'is_muted': !muted,
                                      },
                                    );
                                  }),
                          )
                        : null,
                  );
                },
              ),
            if (admin)
              TextButton(
                onPressed: busy
                    ? null
                    : () => perform(() async {
                        if (await confirm(c, 'Sprachchat für alle beenden?') &&
                            mounted) {
                          await invoke('endGroupCall');
                          await refresh();
                        }
                      }),
                child: const Text('Sprachchat beenden'),
              ),
          ],
          if (call == null && error != null)
            TextButton(
              onPressed: refresh,
              child: const Text('Erneut versuchen'),
            ),
        ],
      ),
    );
  }
}

class VoiceDock extends StatefulWidget {
  final Session session;
  final Widget child;
  const VoiceDock(this.session, this.child, {super.key});
  @override
  State<VoiceDock> createState() => _VoiceDock();
}

class _VoiceDock extends State<VoiceDock> {
  @override
  void dispose() {
    final audio = GroupAudio.active.value;
    if (audio?.session == widget.session) audio?.leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: GroupAudio.active,
    child: widget.child,
    builder: (c, a, child) => Stack(
      fit: StackFit.expand,
      children: [
        child!,
        if (a != null && a.session == widget.session)
          Positioned(
            right: 12,
            top: MediaQuery.paddingOf(c).top + 72,
            child: ListenableBuilder(
              listenable: a,
              builder: (_, _) => !a.minimized
                  ? const SizedBox.shrink()
                  : Material(
                      borderRadius: BorderRadius.circular(26),
                      color: Theme.of(c).colorScheme.surface,
                      elevation: 4,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(a.muted ? Icons.headphones : Icons.mic),
                            tooltip: 'Sprachchat öffnen',
                            onPressed: () {
                              final nav = alertNav(widget.session).currentState;
                              if (nav != null && !a.closing) {
                                a.minimize(false);
                                nav.push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        GroupVoice(a.session, a.chat, a.id),
                                  ),
                                );
                              }
                            },
                          ),
                          IconButton(
                            tooltip: 'Sprachchat verlassen',
                            icon: const Icon(Icons.call_end, color: Colors.red),
                            onPressed: a.leave,
                          ),
                        ],
                      ),
                    ),
            ),
          ),
      ],
    ),
  );
}
