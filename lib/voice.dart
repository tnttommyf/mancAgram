import 'power_mode.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'opus.dart';

import 'package:path_provider/path_provider.dart';

import 'appearance.dart';
import 'session.dart';
import 'telegram.dart';

Future<void> initPlayback() async {
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.mancagram.app.playback',
      androidNotificationChannelName: 'mancAgram',
      androidNotificationOngoing: true,
      androidResumeOnClick: false,
    ).timeout(const Duration(seconds: 6));
  } catch (_) {
    /* Foreground playback remains available if the OS declines. */
  }
}

String stamp(Duration v) =>
    '${v.inMinutes}:${v.inSeconds.remainder(60).toString().padLeft(2, "0")}';
List<int> unpackWave(String raw) {
  try {
    final b = base64Decode(raw);
    return List.generate(b.length * 8 ~/ 5, (i) {
      final offset = i * 5, index = offset ~/ 8;
      final value = b[index] | ((index + 1 < b.length ? b[index + 1] : 0) << 8);
      return (value >> (offset % 8)) & 31;
    });
  } on FormatException {
    return [];
  }
}

String packWave(List<int> levels) {
  if (levels.isEmpty) {
    return '';
  }
  final count = math.min(100, levels.length);
  final out = Uint8List((count * 5 + 7) ~/ 8);
  for (int i = 0; i < count; i++) {
    var value = 0;
    for (
      var j = i * levels.length ~/ count;
      j < (i + 1) * levels.length ~/ count;
      j++
    ) {
      value = math.max(value, levels[j].clamp(0, 31));
    }
    final offset = i * 5, index = offset ~/ 8, word = value << (offset % 8);
    out[index] |= word & 255;
    if (index + 1 < out.length) {
      out[index + 1] |= word >> 8;
    }
  }
  return base64Encode(out);
}

class Wave extends CustomPainter {
  final List<int> data;
  final double fraction;
  final Color color;
  Wave(this.data, this.fraction, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final count = math.max(1, size.width ~/ 4);
    final pen = Paint()
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < count; i++) {
      final x = (i + .5) * size.width / count;
      final amplitude = data.isEmpty ? 0 : data[i * data.length ~/ count];
      final h = 1 + amplitude / 31 * (size.height / 2 - 2);
      pen.color = i / count < fraction ? color : color.withValues(alpha: .42);
      canvas.drawLine(
        Offset(x, size.height / 2 - h),
        Offset(x, size.height / 2 + h),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(Wave old) => true;
}

class AudioBus {
  static final player = AudioPlayer();
  static Future<void> Function()? suspendHub;
  static VoidCallback? resumeHub;
  static bool recording = false;
  static Future<void> beginRecording() async {
    recording = true;
    await suspendHub?.call();
    await stop();
  }

  static void endRecording() {
    if (!recording) return;
    recording = false;
    if (Platform.isIOS && active.value == null) {
      unawaited(_releaseInput(revision, resumeHub));
    } else {
      resumeHub?.call();
    }
  }

  static Future<void> _releaseInput(int turn, VoidCallback? resume) async {
    // The recorder removes its interruption observer but leaves playAndRecord
    // active. Release the input before handing audio back to dictation or Hub.
    bool idle() =>
        !recording &&
        active.value == null &&
        turn == revision &&
        resume == resumeHub;
    try {
      final audio = await AudioSession.instance;
      if (idle()) await audio.setActive(false);
    } catch (_) {
      // A system interruption may have deactivated this session already.
    }
    if (idle()) resume?.call();
  }

  static final active = ValueNotifier<Object?>(null);
  static int revision = 0;
  static final preparing = ValueNotifier<Object?>(null);
  static Directory? converted;
  static Future<void> stop([Object? key]) async {
    if (active.value == null || (key != null && key != active.value)) {
      return;
    }
    ++revision;
    active.value = null;
    preparing.value = null;
    final old = converted;
    converted = null;
    await player.stop();
    if (!recording && key != null) resumeHub?.call();
    if (old != null && await old.exists()) {
      await old.delete(recursive: true);
    }
  }

  static Future<void> play(Object key, Future<String> Function() source) async {
    if (preparing.value == key) {
      return;
    }
    if (active.value == key) {
      if (player.processingState == ProcessingState.completed) {
        await player.seek(Duration.zero);
      } else if (player.playing) {
        await player.pause();
        return;
      }
      await player.play();
      if (active.value == key &&
          player.processingState == ProcessingState.completed &&
          !recording) {
        resumeHub?.call();
      }
      return;
    }
    await suspendHub?.call();
    await stop();
    final token = ++revision;
    preparing.value = key;
    active.value = key;
    try {
      var path = await source();
      if (token != revision) {
        return;
      }
      if (Platform.isIOS) {
        final file = File(path);
        final handle = await file.open();
        final bytes = await handle.read(36);
        await handle.close();
        final isMp4 =
            bytes.length >= 8 && latin1.decode(bytes.sublist(4, 8)) == 'ftyp';
        final isMp3 =
            bytes.length >= 3 &&
            (latin1.decode(bytes.take(3).toList()) == 'ID3' ||
                bytes[0] == 255 && (bytes[1] & 224) == 224);
        if ((isMp4 || isMp3) &&
            !path.toLowerCase().endsWith(isMp4 ? '.m4a' : '.mp3')) {
          final dir = await (await getTemporaryDirectory()).createTemp(
            'speech-',
          );
          try {
            final copy = await file.copy(
              '${dir.path}/note.${isMp4 ? "m4a" : "mp3"}',
            );
            if (token != revision) {
              await dir.delete(recursive: true);
              return;
            }
            converted = dir;
            path = copy.path;
          } catch (_) {
            await dir.delete(recursive: true);
            rethrow;
          }
        } else if (bytes.length >= 36 &&
            ascii.decode(bytes.take(4).toList(), allowInvalid: true) ==
                'OggS' &&
            latin1.decode(bytes).contains('OpusHead')) {
          final dir = await (await getTemporaryDirectory()).createTemp(
            'speech-',
          );
          try {
            final out = '${dir.path}/note.caf';
            await compute(convertVoice, (path, out));
            if (token != revision) {
              await dir.delete(recursive: true);
              return;
            }
            converted = dir;
            path = out;
          } catch (_) {
            if (await dir.exists()) {
              await dir.delete(recursive: true);
            }
            rethrow;
          }
        }
      }
      if (token != revision) {
        return;
      }
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.speech());
      if (token != revision) {
        return;
      }
      await player
          .setAudioSource(
            AudioSource.uri(
              Uri.file(path),
              tag: MediaItem(id: 'audio-$token', title: 'mancAgram'),
            ),
          )
          .timeout(const Duration(seconds: 20));
      if (token == revision) {
        preparing.value = null;
        await player.setSpeed(1);
        await player.setVolume(1);
        await player.play();
        if (token == revision &&
            player.processingState == ProcessingState.completed &&
            !recording) {
          resumeHub?.call();
        }
      }
    } catch (_) {
      if (token == revision) {
        await stop(key);
        rethrow;
      }
    }
  }
}

class VoiceNote extends StatefulWidget {
  final Session s;
  final Json note;
  final bool music;
  const VoiceNote(this.s, this.note, {super.key, this.music = false});
  @override
  State<VoiceNote> createState() => _VoiceNote();
}

class _VoiceNote extends State<VoiceNote> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => AudioBus.active.value == identity;
  @override
  void initState() {
    super.initState();
    AudioBus.active.addListener(updateKeepAlive);
  }

  final identity = Object();
  StreamSubscription<PlayerState>? earEvents;
  bool ear=false;
  void near(bool value){
    if(value==ear)return;
    ear=value;
    device68.invokeMethod<void>('ear',value).ignore();
  }
  void refreshEar(){
    if(AudioBus.active.value!=identity){near(false);return;}
    track(AudioBus.player.playerState);
  }
  void track(PlayerState state)=>near(AudioBus.active.value==identity&&state.playing&&state.processingState==ProcessingState.ready&&!widget.music&&widget.s.preferences.options['ear68']==true);
  double? scrub;
  @override
  void dispose() {
    if(earEvents!=null){
      widget.s.preferences.removeListener(refreshEar);
      AudioBus.active.removeListener(refreshEar);
      earEvents?.cancel();
    }
    near(false);
    AudioBus.active.removeListener(updateKeepAlive);
    if (AudioBus.active.value == identity) {
      scheduleMicrotask(() => AudioBus.stop(identity));
    }
    super.dispose();
  }

  Future<void> toggle() async {
    try {
      if(!widget.music && earEvents==null){
        widget.s.preferences.addListener(refreshEar);
        AudioBus.active.addListener(refreshEar);
        earEvents=AudioBus.player.playerStateStream.listen(track);
      }
      await AudioBus.play(
        identity,
        () => widget.s
            .download(widget.note[widget.music ? 'audio' : 'voice'])
            .timeout(const Duration(seconds: 45)),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'Audio nicht abspielbar. Erneut versuchen.',
                'Unable to play audio. Try again.',
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SizedBox(
      width: 264,
      child: ValueListenableBuilder(
        valueListenable: AudioBus.active,
        builder: (c, key, _) {
          final active = key == identity;
          final player = active ? AudioBus.player : null;
          final data = unpackWave(widget.note['waveform'] ?? '');
          return StreamBuilder<PlayerState>(
            stream: player?.playerStateStream,
            builder: (c, state) => StreamBuilder<Duration>(
              stream: player?.positionStream,
              builder: (c, position) {
                final total =
                    player?.duration ??
                    Duration(seconds: widget.note['duration'] ?? 0);
                final length = math.max(1, total.inMilliseconds);
                final pos = active
                    ? position.data ?? Duration.zero
                    : Duration.zero;
                final value =
                    scrub ?? (pos.inMilliseconds / length).clamp(0.0, 1.0);
                final playing =
                    player?.playing == true &&
                    player?.processingState != ProcessingState.completed;
                return Row(
                  children: [
                    IconButton(
                      constraints: const BoxConstraints.tightFor(
                        width: 38,
                        height: 44,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: toggle,
                      icon: ValueListenableBuilder(
                        valueListenable: AudioBus.preparing,
                        builder: (_, key, _) => key == identity
                            ? const SizedBox.square(
                                dimension: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                playing
                                    ? Icons.pause_circle_filled
                                    : Icons.play_circle_fill,
                                size: 32,
                              ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LayoutBuilder(
                            builder: (c, b) {
                              void seek(double x, bool end) {
                                final fraction = (x / b.maxWidth).clamp(
                                  0.0,
                                  1.0,
                                );
                                if (end) {
                                  player?.seek(
                                    Duration(
                                      milliseconds: (fraction * length).round(),
                                    ),
                                  );
                                }
                                setState(() => scrub = end ? null : fraction);
                              }

                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapUp: active
                                    ? (v) => seek(v.localPosition.dx, true)
                                    : null,
                                onHorizontalDragUpdate: active
                                    ? (v) => seek(v.localPosition.dx, false)
                                    : null,
                                onHorizontalDragEnd: active
                                    ? (_) => seek(
                                        (scrub ?? value) * b.maxWidth,
                                        true,
                                      )
                                    : null,
                                child: CustomPaint(
                                  size: Size(b.maxWidth, 26),
                                  painter: Wave(
                                    data,
                                    value,
                                    DefaultTextStyle.of(c).style.color ??
                                        Theme.of(c).colorScheme.primary,
                                  ),
                                ),
                              );
                            },
                          ),
                          Text(
                            '${stamp(Duration(milliseconds: (value * length).round()))} / ${stamp(total)}',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    if (active)
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 40),
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () async {
                          final speed = player.speed == 1
                              ? 1.5
                              : player.speed == 1.5
                              ? 2.0
                              : 1.0;
                          await player.setSpeed(speed);
                          if (mounted) {
                            setState(() {});
                          }
                        },
                        child: Text(
                          '${player!.speed.toString().replaceFirst(".0", "")}×',
                        ),
                      ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}
