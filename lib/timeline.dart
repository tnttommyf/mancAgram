import 'dart:async';
import 'video_transfer.dart';
import 'silent_gif.dart';
import 'power_mode.dart';
import 'date_settings.dart';
import 'finish.dart';
import 'creative_library.dart';
import 'votes.dart';
import 'stories.dart' show Stories;
import 'glass_sheet.dart';
import 'history.dart' show username;
import 'user_link.dart';
import 'documents.dart';
import 'preferences.dart';
import 'profile_parts.dart' show followLink;

import 'gallery.dart' show SenderPhoto, Portraits, best;
import 'timed_media.dart';

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:animated_stickers/animated_stickers.dart' as animated;

import 'voice.dart';

import 'package:lottie/lottie.dart';
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';

import 'glass.dart';
import 'session.dart';
import 'appearance.dart';
import 'telegram.dart';
import 'profile.dart';
import 'search.dart';
import 'images.dart';

String summary(Json? m) {
  final d = m?['content'];
  final part = d?['text'] ?? d?['caption'];
  final text = part is Json ? part['text'] : part;
  if (text is String && text.isNotEmpty) return text;
  return switch (d?['@type']) {
    'messageDice' =>
      '${d['emoji']}${(d['value'] ?? 0) > 0 ? ' ${d['value']}' : ''}',
    'messagePinMessage' => '📌',
    'messagePhoto' => '📷',
    'messageAnimation' => 'GIF',
    'messageVoiceNote' => '🎙️',
    'messageVideo' => '🎞️',
    'messageSticker' => d['sticker']['emoji'] ?? 'Sticker',
    'messageDocument' => d['document']['file_name'],
    'messagePoll' => d['poll']['question']['text'],
    'messageAnimatedEmoji' => d['emoji'],
    'messageAudio' => d['audio']['title'],
    null => '',
    _ => '…',
  };
}

Color senderColor(BuildContext c, int id) => HSLColor.fromAHSL(
  1,
  ((id.abs() * 137) % 360).toDouble(),
  .67,
  Theme.of(c).brightness == Brightness.dark ? 0.76 : .33,
).toColor();
void showUser(BuildContext c, Session s, Json who) {
  final id = who['user_id'];
  if (id != null) {
    Navigator.push(c, MaterialPageRoute(builder: (_) => Profile(s, id)));
  }
}

// Valid Unicode properties on Dart VM, covered by the emoji tests.
final _pictograph = RegExp(
  // ignore: valid_regexps
  r'\p{Extended_Pictographic}|\p{Emoji_Presentation}|[0-9#*]\uFE0F?\u20E3',
  unicode: true,
);
double? emojiSize(Json? data) {
  final type = data?['@type'];
  final text = switch (type) {
    'messageAnimatedEmoji' => data!['emoji'],
    'messageText' => data!['text']?['text'],
    _ => null,
  };
  if (text is! String ||
      text.isEmpty ||
      text.length > 256 ||
      ((data?['text']?['entities'] as List?) ?? []).isNotEmpty) {
    return null;
  }
  final chars = text.characters.where((v) => v.trim().isNotEmpty).toList();
  if (chars.isEmpty || chars.length > 6 || !chars.every(_pictograph.hasMatch)) {
    return null;
  }
  return chars.length == 1
      ? 64
      : chars.length <= 3
      ? 48
      : 40;
}

class CaptionSurface extends StatelessWidget {
  final Preferences preferences;
  final bool own;
  final Widget child;
  final bool expand, bare;
  const CaptionSurface(
    this.preferences,
    this.own,
    this.child, {
    this.expand = true,
    this.bare = false,
    super.key,
  });
  static Color ground(BuildContext c, Preferences prefs, bool own) =>
      Color.alphaBlend(
        bubbleColor(c, prefs, own).withValues(alpha: .86),
        Theme.of(c).colorScheme.surface.withValues(alpha: 1),
      );
  @override
  Widget build(BuildContext context) {
    if (bare) return child;
    final bg = ground(context, preferences, own);
    return Container(
      width: expand ? double.infinity : null,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(13),
      ),
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
      child: DefaultTextStyle.merge(
        style: TextStyle(
          color:
              personalInk(context, preferences, own, bg) ??
              preferences.color(own ? 'sentFont' : 'receivedFont') ??
              readable(bg, preferences.color('font')),
          fontWeight: FontWeight.w600,
        ),
        child: child,
      ),
    );
  }
}

class RichMessage extends StatefulWidget {
  final Json text;
  final Session? session;
  final ValueChanged<Offset>? onMessageHold;
  final int? photoChat;
  final bool photoOwn;
  const RichMessage(
    this.text, {
    this.session,
    this.onMessageHold,
    this.photoChat,
    this.photoOwn = false,
    super.key,
  });
  @override
  State<RichMessage> createState() => _RichMessage();
}

class _RichMessage extends State<RichMessage> {
  bool revealed = false;
  final taps = <String, TapGestureRecognizer>{};
  void clear() {
    for (final t in taps.values) {
      t.dispose();
    }
    taps.clear();
  }

  @override
  void dispose() {
    clear();
    super.dispose();
  }

  @override
  void didUpdateWidget(RichMessage old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) revealed = false;
  }

  @override
  Widget build(BuildContext c) {
    final String text = widget.text['text'] ?? '';
    final entities = (widget.text['entities'] as List? ?? []).cast<Json>();
    TextStyle? caption;
    final session = widget.session, id = widget.photoChat;
    final theme = Theme.of(c);
    var linkColor =
        theme.extension<CoverLight>()?.link ?? theme.colorScheme.primary;
    if (session != null && id != null) {
      final p = session.preferences.forChat(id);
      final ground = CaptionSurface.ground(c, p, widget.photoOwn);
      final ink =
          personalInk(c, p, widget.photoOwn, ground) ??
          p.color(widget.photoOwn ? 'sentFont' : 'receivedFont') ??
          readable(ground, p.color('font'));
      linkColor = readable(ground, linkColor);
      caption = TextStyle(
        color: ink,
        fontWeight: FontWeight.w600,
        height: 1.35,
        fontSize: chatTextSize(p),
      );
    }
    if (entities.isEmpty) return Text(text, style: caption);
    final positions = {0, text.length};
    for (final e in entities) {
      final int a = e['offset'], b = a + (e['length'] as int);
      if (a >= 0 && b <= text.length) {
        positions.add(a);
        positions.add(b);
      }
    }
    final points = positions.toList()..sort();
    final spans = <InlineSpan>[];
    for (int i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      final value = text.substring(a, b);
      TextStyle style = const TextStyle();
      String? link;
      String? custom;
      bool hidden = false;
      final lines = <TextDecoration>[];
      for (final e in entities) {
        final int start = e['offset'];
        if (start > a || start + e['length'] < b) continue;
        final t = e['type'];
        switch (t['@type']) {
          case 'textEntityTypeCustomEmoji':
            custom = t['custom_emoji_id']?.toString();
          case 'textEntityTypeBold':
            style = style.copyWith(
              fontWeight: caption == null ? FontWeight.bold : FontWeight.w800,
            );
          case 'textEntityTypeItalic':
            style = style.copyWith(fontStyle: FontStyle.italic);
          case 'textEntityTypeUnderline':
            lines.add(TextDecoration.underline);
          case 'textEntityTypeStrikethrough':
            lines.add(TextDecoration.lineThrough);
          case 'textEntityTypeCode':
          case 'textEntityTypePre':
          case 'textEntityTypePreCode':
            style = style.copyWith(
              fontFamily: 'monospace',
              backgroundColor: Colors.black12,
            );
          case 'textEntityTypeBlockQuote':
          case 'textEntityTypeExpandableBlockQuote':
            style = style.copyWith(
              backgroundColor: Colors.blue.withValues(alpha: .12),
              fontStyle: FontStyle.italic,
            );
          case 'textEntityTypeSpoiler':
            hidden = !revealed;
          case 'textEntityTypeTextUrl':
            link = t['url'];
          case 'textEntityTypeUrl':
            link = text.substring(start, start + (e['length'] as int));
          case 'textEntityTypeMentionName':
            link = 'tg://user?id=${t['user_id']}';
          case 'textEntityTypeMention':
            link =
                'https://t.me/${text.substring(start + 1, start + (e['length'] as int))}';
        }
      }
      TapGestureRecognizer? tap;
      if (hidden || link != null) {
        final session = widget.session;
        final target = hidden || link == null || session == null
            ? null
            : userTarget(link);
        final key = hidden ? 'spoiler' : 'link:$link';
        tap = taps.putIfAbsent(
          key,
          () => target == null ? TapGestureRecognizer() : UserLinkTap(),
        );
        if (tap is UserLinkTap && target != null && session != null) {
          tap.hold.onLongPressStart = (details) {
            final point = details.globalPosition;
            copyUserMenu(
              c,
              session,
              target,
              point,
              widget.onMessageHold == null
                  ? null
                  : () => widget.onMessageHold!(point),
            );
          };
        }
        tap.onTap = () async {
          if (hidden) {
            setState(() => revealed = true);
            return;
          }
          final uri = Uri.tryParse(
            link!.contains('://') ? link : 'https://$link',
          );
          final s = widget.session;
          if (uri != null && s != null && uri.userInfo.isEmpty) {
            final uid = int.tryParse(uri.queryParameters['id'] ?? '');
            if (uri.scheme == 'tg' &&
                uri.host == 'user' &&
                uid != null &&
                uid > 0) {
              await Navigator.push(
                c,
                MaterialPageRoute(builder: (_) => Profile(s, uid)),
              );
              return;
            }
            if (uri.scheme == 'tg' ||
                const {
                  't.me',
                  'telegram.me',
                  'telegram.dog',
                  'www.t.me',
                  'www.telegram.me',
                }.contains(uri.host) ||
                uri.host.endsWith('.t.me')) {
              await followLink(c, s, uri.toString());
              return;
            }
          }
          if (uri == null ||
              !['https', 'http'].contains(uri.scheme) ||
              uri.host.isEmpty) {
            return;
          }
          final ok = await showDialog<bool>(
            context: c,
            builder: (ctx) => GlassAlert(
              title: Text(uri.host),
              content: Text(uri.toString()),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(tr(ctx, 'Abbrechen', 'Cancel')),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(tr(ctx, 'Öffnen', 'Open')),
                ),
              ],
            ),
          );
          if (ok == true) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        };

        if (!hidden) {
          style = style.copyWith(color: linkColor, fontWeight: FontWeight.w800);
          final userLink = link != null && userTarget(link) != null;
          if (userLink) {
            lines.remove(TextDecoration.underline);
          } else {
            lines.add(TextDecoration.underline);
          }
        }
      }
      if (custom != null && !hidden && tap == null && widget.session != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: MessageEmoji(
              widget.session!,
              value,
              caption?.fontSize ?? DefaultTextStyle.of(c).style.fontSize ?? 16,
              custom: custom,
              key: ValueKey((custom, a)),
            ),
          ),
        );
        continue;
      }
      spans.add(
        TextSpan(
          text: hidden
              ? '▰▰▰'
              : caption == null &&
                    tap != null &&
                    RegExp(
                      r'^(https?://|t.me/)',
                      caseSensitive: false,
                    ).hasMatch(value)
              ? '🔗 $value'
              : value,
          style: style.copyWith(decoration: TextDecoration.combine(lines)),
          recognizer: tap,
        ),
      );
    }
    return Text.rich(TextSpan(children: spans), style: caption);
  }
}

// TDLib transports animated emoji as sticker files, but their layout stays inline.
class MessageEmoji extends StatefulWidget {
  final Session session;
  final String text;
  final double size;
  final Json? animation;
  final String? custom;
  const MessageEmoji(
    this.session,
    this.text,
    this.size, {
    this.animation,
    this.custom,
    super.key,
  });
  @override
  State<MessageEmoji> createState() => _MessageEmoji();
}

class _MessageEmoji extends State<MessageEmoji> {
  ScrollPosition? position;
  bool visible = false, scheduled = false, active = true;
  Future<Json?>? data;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = Scrollable.maybeOf(context)?.position;
    if (next != position) {
      position?.removeListener(check);
      position = next;
      position?.addListener(check);
    }
    active = TickerMode.valuesOf(context).enabled;
    check();
  }

  void check() {
    if (scheduled) return;
    scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      scheduled = false;
      if (!mounted) return;
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final view = Scrollable.maybeOf(context)?.context.findRenderObject();
      final rect = box.localToGlobal(Offset.zero) & box.size;
      final area = view is RenderBox && view.hasSize
          ? view.localToGlobal(Offset.zero) & view.size
          : Offset.zero & MediaQuery.sizeOf(context);
      final show = active && rect.overlaps(area);
      if (show != visible) setState(() => visible = show);
    });
  }

  Future<Json?> resolve() async {
    if (widget.custom != null) {
      final r = await widget.session.api.call('getCustomEmojiStickers', {
        'custom_emoji_ids': [widget.custom],
      });
      return (r['stickers'] as List).whereType<Json>().firstOrNull;
    }
    final a =
        widget.animation ??
        await widget.session.api.call('getAnimatedEmoji', {
          'emoji': widget.text,
        });
    return a['sticker'];
  }

  @override
  void dispose() {
    position?.removeListener(check);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fallback = Text(
      widget.text,
      style: TextStyle(fontSize: widget.size, height: 1.16),
    );
    if (!visible || !active) return fallback;
    return FutureBuilder<Json?>(
      future: data ??= resolve(),
      builder: (c, snapshot) {
        final st = snapshot.data;
        final file = st?['sticker'];
        final format = st?['format']?['@type'];
        if (file is! Json || format == null) return fallback;
        final size = MediaQuery.textScalerOf(c).scale(widget.size);
        return SizedBox.square(
          dimension: size,
          child: format == 'stickerFormatWebp'
              ? RemoteImage(
                  widget.session,
                  file,
                  size: size,
                  fit: BoxFit.contain,
                )
              : Playback(
                  widget.session,
                  file,
                  format == 'stickerFormatTgs' ? 'tgs' : 'webm',
                  emojiFallback: fallback,
                  key: ValueKey(file['id']),
                ),
        );
      },
    );
  }
}

class Playback extends StatefulWidget {
  final Session session;
  final Json file;
  final String kind;
  final bool once;
  final bool preview;
  final bool streamVideo;
  final VoidCallback? expand;
  final Json? details;
  final Widget? emojiFallback;
  const Playback(
    this.session,
    this.file,
    this.kind, {
    super.key,
    this.emojiFallback,
    this.once = false,
    this.preview = false,
    this.expand,
    this.streamVideo = false,
    this.details,
  });
  @override
  State<Playback> createState() => _Playback();
}

class _Playback extends State<Playback> {
  VideoPlayerController? video;
  ChatGif? loop;
  String? webm;
  Uint8List? tgs;
  bool failed = false, loading = false;
  late bool manual = widget.details?['loopGif'] == true;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (['gif', 'tgs', 'webm'].contains(widget.kind)) {
      if(!manual && Energy.saving(context)){
        loop?.pause();
      }else if(widget.kind=="gif" && loop!=null && !loading && !failed){
        loop?.play();
      }else if(video==null&&webm==null&&tgs==null&&!loading&&!failed){
        load();
      }
    }
  }

  VideoTransfer? transfer;
  Timer? stall;
  bool get normalVideo => widget.kind == 'video' && widget.details?['video'] is Json;

  void watchPlayback(){
    final v=video;
    if(v==null || !mounted || loading || failed)return;
    if(v.value.hasError || transfer?.failed==true){
      stall?.cancel();
      setState(()=>failed=true);
      v.pause();
      transfer?.stopStreaming();
    }else if(v.value.isBuffering && v.value.isPlaying){
      stall??=Timer(const Duration(seconds:45),(){
        if(mounted && identical(v,video) && v.value.isBuffering){
          v.pause();
          transfer?.stopStreaming();
          setState(()=>failed=true);
        }
      });
    }else{
      stall?.cancel();
      stall=null;
    }
  }

  Future<void> loadVideo()async{
    stall?.cancel();
    stall=null;
    final old=video;
    video=null;
    old?.removeListener(watchPlayback);
    transfer?.dispose();
    final task=transfer=VideoTransfer(widget.session.api,widget.file['id']);
    unawaited(task.start());
    await old?.dispose();
    if(!mounted)return;
    if(widget.streamVideo && widget.details?['supports_streaming']==true &&
       (widget.details?['mime_type']??'video/mp4')=='video/mp4'){
      try{
        final uri=await task.streamUrl();
        if(!mounted)return;
        if(uri!=null){
          final v=video=VideoPlayerController.networkUrl(uri);
          await v.initialize().timeout(const Duration(seconds:18));
        }
      }catch(_){
        if(!mounted)return;
        task.stopStreaming();
        final broken=video;
        video=null;
        await broken?.dispose();
      }
    }
    if(video==null){
      final path=await task.file;
      if(!mounted)return;
      video=VideoPlayerController.file(File(path));
      await video!.initialize().timeout(const Duration(seconds:25));
    }
    if(!mounted)return;
    video!.addListener(watchPlayback);
    task.addListener(watchPlayback);
    await video!.play();
  }

  Future<void> load() async {
    if (loading) return;
    loading = true;
    failed = false;
    try {
      if(normalVideo){
        await loadVideo();
        return;
      }
      if (widget.kind == 'gif') {
        final silent = loop = ChatGif(
          widget.file,
          () => widget.session.download(widget.file),
        );
        await silent.ready;
        if (mounted && (manual || !Energy.saving(context))) {
          await silent.play();
        }
        return;
      }
      final file = File(await widget.session.download(widget.file));
      if (!mounted) return;
      switch (widget.kind) {
        case 'tgs':
          final bytes = await file.readAsBytes();
          tgs = Uint8List.fromList(gzip.decode(bytes));
        case 'webm':
          webm = file.path;
        default:
          final v = video = VideoPlayerController.file(file);
          await v.initialize();
          if (!mounted) return;
          await v.setLooping(widget.kind == 'gif');
          if (widget.kind != 'video') {
            await v.setVolume(0);
          }
          if(mounted && (widget.kind=="video" || manual || !Energy.saving(context)))await v.play();
      }
    } catch (_) {
      failed = true;
    } finally {
      loading = false;
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    stall?.cancel();
    transfer?.dispose();
    loop?.dispose();
    video?.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    if(failed && normalVideo){
      return Center(child:IconButton.filled(
        tooltip:tr(c,'Video erneut laden','Retry video'),
        icon:const Icon(Icons.refresh),onPressed:(){load();setState((){});},
      ));
    }
    if (failed) {
      return widget.emojiFallback ?? const Icon(Icons.broken_image_outlined);
    }
    if(!manual && const ["gif","tgs","webm","imageGif"].contains(widget.kind) && Energy.saving(context)){
      return Center(child:IconButton(icon:const Icon(Icons.play_circle_outline),onPressed:(){
        setState(()=>manual=true);
        if(widget.kind=="imageGif")return;
        if(loop!=null){loop!.play();}else if(webm==null&&tgs==null){load();}
      }));
    }
    if (loading) {
      if(normalVideo && transfer!=null)return VideoProgress(transfer!);
      return widget.emojiFallback ??
          const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          );
    }
    if(widget.kind=="imageGif"){
      return RemoteImage(widget.session,widget.file,size:236,fit:BoxFit.contain);
    }
    if(loop case final silent?){return Center(child:AspectRatio(aspectRatio:silent.size.aspectRatio,child:silent.frame));}
    if (tgs != null) {
      return Lottie.memory(
        tgs!,
        repeat: !widget.once,
        fit: BoxFit.contain,
        errorBuilder: widget.emojiFallback == null
            ? null
            : (_, _, _) => widget.emojiFallback!,
      );
    }
    if (webm != null) {
      return animated.Sticker(
        source: animated.StickerSource.file(webm!),
        width: 120,
        height: 120,
        errorBuilder: (_, _, _) =>
            widget.emojiFallback ?? const Icon(Icons.broken_image_outlined),
      );
    }
    final v = video;
    if (v == null) {
      final thumb = widget.details?['thumbnail']?['file'];
      final seconds = widget.details?['duration'];
      final width = widget.details?['width'] ?? 0,
          height = widget.details?['height'] ?? 0;
      return AspectRatio(
        aspectRatio: width > 0 && height > 0 ? width / height : 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (normalVideo && thumb == null)
              ColoredBox(color: Theme.of(c).colorScheme.surfaceContainerHighest)
            else
              const ColoredBox(color: Colors.black87),
            if (thumb is Json)
              RemoteImage(
                widget.session,
                thumb,
                size: 240,
                fit: BoxFit.contain,
              ),
            if (widget.expand != null)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.expand,
                child: Semantics(label: tr(c, 'Vollbild', 'Full screen'), button: true),
              ),
            Center(
              child: IconButton.filled(
                icon: const Icon(Icons.play_circle_fill, size: 38),
                onPressed: () {
                  load();
                  setState(() {});
                },
              ),
            ),
            if (seconds is int)
              Positioned(
                right: 10,
                bottom: 8,
                child: IgnorePointer(
                  child: ColoredBox(
                    color: Colors.black54,
                    child: Text(
                      stamp(Duration(seconds: seconds)),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }
    final frame = AspectRatio(
      aspectRatio: v.value.aspectRatio,
      child: VideoPlayer(v),
    );
    if (widget.kind != 'video') return Center(child: frame);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: GestureDetector(
            onTap: () => v.value.isPlaying ? v.pause() : v.play(),
            child: widget.expand == null
                ? frame
                : Stack(
                    children: [
                      frame,
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconButton(
                          tooltip: tr(c, 'Vollbild', 'Full screen'),
                          icon: const Icon(
                            Icons.fullscreen,
                            color: Colors.white,
                          ),
                          onPressed: () {
                            v.pause();
                            widget.expand!();
                          },
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        if (normalVideo && transfer!=null)
          ListenableBuilder(listenable:transfer!,builder:(c,_)=>transfer!.complete
            ?const SizedBox.shrink():LinearProgressIndicator(value:transfer!.progress,minHeight:2)),
        VideoProgressIndicator(v, allowScrubbing: true),
      ],
    );
  }
}

class StickerTile extends StatelessWidget {
  final Session session;
  final Json sticker;
  final double size;
  final bool once;
  const StickerTile(
    this.session,
    this.sticker, {
    super.key,
    this.once = false,
    this.size = 120,
  });
  @override
  Widget build(BuildContext c) {
    final f = sticker['sticker'] as Json;
    final format = sticker['format']['@type'];
    return SizedBox.square(
      dimension: size,
      child: format == 'stickerFormatWebp'
          ? RemoteImage(session, f, size: size, fit: BoxFit.contain)
          : Playback(
              session,
              f,
              format == 'stickerFormatTgs' ? 'tgs' : 'webm',
              once: once,
              key: ValueKey(f['id']),
            ),
    );
  }
}

const _chatGifWidth = 236.0 * 1.2;
const _chatGifHeight = 210.0 * 1.2;

class MediaPart extends StatelessWidget {
  final Session session;
  final Json data;
  final VoidCallback? onPhoto;
  final Json? message;
  final bool sizedPhoto;
  const MediaPart(
    this.session,
    this.data, {
    super.key,
    this.sizedPhoto = false,
    this.onPhoto,
    this.message,
  });
  @override
  Widget build(BuildContext c) {
    final preview = data['link_preview'];
    if (data['@type'] == 'messageText' &&
        preview is Json &&
        preview['type']?['@type'] == 'linkPreviewTypeChat' &&
        const {
          'inviteLinkChatTypeBasicGroup',
          'inviteLinkChatTypeSupergroup',
        }.contains(preview['type']?['type']?['@type']) &&
        preview['url'] is String) {
      final photo = best(preview['type']['photo']);
      final desc = preview['description']?['text'];
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  preview['title'] ?? '',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              if (photo != null) ClipOval(child: RemoteImage(session, photo)),
            ],
          ),
          if (desc is String && desc.isNotEmpty) Text(desc),
          TextButton.icon(
            onPressed: () => followLink(c, session, preview['url']),
            icon: const Icon(Icons.groups),
            label: Text(tr(c, 'GRUPPE ÖFFNEN', 'OPEN GROUP')),
          ),
        ],
      );
    }
    if (expiredMedia(data)) return Text(tr(c, 'Abgelaufen', 'Expired'));
    if (message != null && timedMedia(message!)) {
      if (message!['is_outgoing'] == true && data['@type'] == 'messagePhoto') {
        return SenderPhoto(session, message!);
      }
      return timedLabel(c, session, message!);
    }
    if (data['is_secret'] == true) return const Icon(Icons.timer, size: 32);
    if (data['@type'] == 'messagePhoto') {
      return ChatPhotoView(
        data,
        session.api,
        open: onPhoto,
        card: muvyCard(session, message),
        sizedByRow: sizedPhoto,
        matchColumn:
            message?['reply_markup']?['@type'] == 'replyMarkupInlineKeyboard',
      );
    }
    if (data['has_spoiler'] == true) {
      return ExpansionTile(
        title: const Text('Spoiler'),
        children: [
          MediaPart(
            session,
            {...data, 'has_spoiler': false},
            message: message,
            onPhoto: onPhoto,
          ),
        ],
      );
    }
    switch (data['@type']) {
      case 'messageDocument':
        return message == null
            ? const SizedBox.shrink()
            : DocumentCard(
                session,
                message!,
                key: ValueKey(data['document']['document']['id']),
              );
      case 'messageSticker':
        return GestureDetector(
          onTap: () => session.contentProtected(message?['chat_id'])
              ? null
              : session.guard(() => openReceived(c, session, data['sticker'])),
          child: StickerTile(session, data['sticker'], size: 140),
        );
      case 'messageVoiceNote':
        return VoiceNote(session, data['voice_note']);
      case 'messageAudio':
        return VoiceNote(session, data['audio'], music: true);
      case 'messageVideo':
        return Playback(
          session,
          data['video']['video'],
          'video',
          details: data['video'],
          streamVideo: message!=null && !timedMedia(message!) &&
              !session.contentProtected(message!['chat_id']) && data['is_secret']!=true,
          expand: onPhoto,
        );
      case 'messageVideoNote':
        return ClipRRect(
          borderRadius: BorderRadius.circular(46),
          child: Playback(
            session,
            data['video_note']['video'],
            'video',
            details: data['video_note'],
          ),
        );
      case 'messageAnimation':
        final a = data['animation'];
        final double ratio = (a['width'] ?? 0) > 0 && (a['height'] ?? 0) > 0
            ? a['width'] / a['height']
            : 1.0;
        final gif = a['mime_type'] == 'image/gif';
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            final Json file = {
              if (gif) ...a['animation'] as Json
              else 'chatVideo': {...a as Json, 'video': a['animation'], 'loopGif': true},
              'sourceChat': message?['chat_id'],
            };
            Navigator.push(c, MaterialPageRoute(
              builder: (_) => Portraits(session, [file], 0, false, null),
            ));
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 236, maxHeight: 210),
            child: AspectRatio(
              aspectRatio: ratio,
              child: IgnorePointer(
                child: Playback(session, a['animation'], gif ? 'imageGif' : 'gif',
                    key: ValueKey(a['animation']['id'])),
              ),
            ),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class Quote extends StatefulWidget {
  final Session s;
  final Json message;
  final ValueChanged<int>? onOriginal;
  const Quote(this.s, this.message, {super.key, this.onOriginal});
  @override
  State<Quote> createState() => _Quote();
}

class _Quote extends State<Quote> {
  Future<String>? preview;
  int? previewId;
  late final r = widget.message['reply_to'];
  late final int chat = (r['chat_id'] ?? 0) == 0
      ? widget.message['chat_id']
      : r['chat_id'];
  late final original = widget.s.api.call('getMessage', {
    'chat_id': chat,
    'message_id': r['message_id'],
  });
  @override
  Widget build(BuildContext c) => FutureBuilder<Json>(
    future: original,
    builder: (c, s) {
      final m = s.data;
      final origin = r['origin'];
      final sender =
          m?['sender_id'] ??
          switch (origin?['@type']) {
            'messageOriginUser' => <String, dynamic>{
              'user_id': origin['sender_user_id'],
            },
            'messageOriginChat' => <String, dynamic>{
              'chat_id': origin['sender_chat_id'],
            },
            'messageOriginChannel' => <String, dynamic>{
              'chat_id': origin['chat_id'],
            },
            _ => null,
          };
      final int? senderId = sender?['user_id'] ?? sender?['chat_id'];
      final color = senderId == null
          ? Theme.of(c).colorScheme.primary
          : senderColor(c, senderId);
      final Json? data = m?['content'] ?? r['content'];
      final String? kind = data?['@type'];
      final (String, IconData)? media = switch (kind) {
        'messagePhoto' => (tr(c, 'Foto', 'Photo'), Icons.photo_outlined),
        'messageVideo' ||
        'messageVideoNote' => ('Video', Icons.videocam_outlined),
        'messageAnimation' => ('GIF', Icons.gif_box_outlined),
        'messageSticker' => ('Sticker', Icons.sticky_note_2_outlined),
        _ => null,
      };
      final hidden =
          data?['has_spoiler'] == true ||
          data?['is_secret'] == true ||
          m?['self_destruct_type'] != null;
      final Json? thumb = hidden
          ? null
          : firstObject(data?['photo']?['sizes'])?['photo'] ??
                data?['video']?['thumbnail']?['file'] ??
                data?['animation']?['thumbnail']?['file'] ??
                data?['video_note']?['thumbnail']?['file'];
      if (media != null && thumb?['id'] is int && previewId != thumb!['id']) {
        previewId = thumb['id'];
        preview = widget.s.download(thumb);
      }
      final formatted =
          r['quote']?['text'] ?? data?['caption'] ?? data?['text'];
      final body = formatted is Json ? formatted['text'] as String? : null;
      final line = [
        if (media != null) media.$1,
        if (body != null && body.trim().isNotEmpty)
          body
        else if (media == null)
          s.hasError
              ? tr(c, 'Nicht verfügbar', 'Unavailable')
              : m == null
              ? '…'
              : summary(m),
      ].join(' · ');
      final prefs = widget.s.preferences.forChat(widget.message['chat_id']);
      final own = widget.message['is_outgoing'] == true;
      final bg = bubbleColor(c, prefs, own);
      final automatic =
          !own && !prefs.classic && prefs.color('received') == null;
      final finish = automatic ? bubbleFinish(c, prefs, false) : null;
      final ink = readable(bg, prefs.color('font'));
      final accent = senderId == null ? Color.lerp(ink, color, .35)! : color;
      return InkWell(
        onTap: () async {
          try {
            final item = await original;
            if (!c.mounted) return;
            if (widget.onOriginal != null &&
                chat == widget.message['chat_id'] &&
                item['id'] == r['message_id']) {
              widget.onOriginal!(item['id']);
              return;
            }
            await showContext(c, widget.s, item);
          } catch (_) {
            if (c.mounted) {
              ScaffoldMessenger.of(c).showSnackBar(
                SnackBar(
                  content: Text(
                    tr(
                      c,
                      'Originalnachricht nicht verfügbar',
                      'Original message unavailable',
                    ),
                  ),
                ),
              );
            }
          }
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 4),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: finish != null
                  ? [
                      Color.lerp(
                        bg,
                        senderId == null ? finish.trim.color ?? color : color,
                        .24,
                      )!.withValues(alpha: finish.opacity * .86),
                      Color.lerp(
                        bg,
                        color,
                        .08,
                      )!.withValues(alpha: finish.opacity * .7),
                    ]
                  : [
                      Color.alphaBlend(
                        (senderId == null ? ink : color).withValues(
                          alpha: senderId == null ? .09 : .16,
                        ),
                        bg.withValues(alpha: .80),
                      ),
                      Color.alphaBlend(
                        color.withValues(alpha: .10),
                        bg.withValues(alpha: .70),
                      ),
                    ],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                left: 3,
                top: 5,
                bottom: 5,
                width: 2,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 5, 7, 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ListenableBuilder(
                            listenable: widget.s,
                            builder: (context, _) {
                              final title = sender is Json
                                  ? display(widget.s.sender(sender))
                                  : origin?['sender_name'] as String? ?? '';
                              return Text(
                                title.isEmpty
                                    ? tr(c, 'Antwort', 'Reply')
                                    : title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: accent,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              );
                            },
                          ),
                          DefaultTextStyle.merge(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: ink,
                              fontSize: 13,
                              fontWeight: FontWeight.normal,
                            ),
                            child:
                                formatted is Json &&
                                    body != null &&
                                    body.trim().isNotEmpty &&
                                    (formatted['entities'] as List?)
                                            ?.isNotEmpty ==
                                        true
                                ? IgnorePointer(
                                    child: RichMessage(
                                      media == null
                                          ? formatted
                                          : {
                                              'text': line,
                                              'entities': [
                                                for (final entity
                                                    in formatted['entities'])
                                                  <String, dynamic>{
                                                    ...entity,
                                                    'offset':
                                                        entity['offset'] +
                                                        line.length -
                                                        body.length,
                                                  },
                                              ],
                                            },
                                      session: widget.s,
                                    ),
                                  )
                                : Text(line),
                          ),
                        ],
                      ),
                    ),
                    if (media != null) ...[
                      const SizedBox(width: 8),
                      if (!hidden &&
                          kind == 'messageSticker' &&
                          data?['sticker']?['sticker']?['id'] is int)
                        StickerTile(widget.s, data!['sticker'], size: 32)
                      else if (thumb?['id'] is int)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(7),
                          child: SizedBox.square(
                            dimension: 32,
                            child: FutureBuilder<String>(
                              future: preview,
                              builder: (ctx, snap) {
                                final fallback = Icon(
                                  media.$2,
                                  size: 21,
                                  color: accent,
                                );
                                if (!snap.hasData ||
                                    snap.connectionState !=
                                        ConnectionState.done) {
                                  return fallback;
                                }
                                final image = Image.file(
                                  File(snap.requireData),
                                  fit: BoxFit.cover,
                                  cacheWidth:
                                      (32 * MediaQuery.devicePixelRatioOf(ctx))
                                          .ceil(),
                                  errorBuilder: (_, _, _) => fallback,
                                );
                                return kind == 'messageVideo' ||
                                        kind == 'messageVideoNote'
                                    ? Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          image,
                                          const Icon(
                                            Icons.play_circle_fill,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                        ],
                                      )
                                    : image;
                              },
                            ),
                          ),
                        )
                      else
                        Icon(media.$2, size: 21, color: accent),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

// Paint above the actual bubble (including bare media), without changing
// its constraints, content, hit testing or animation state.
class MessageJumpFrame extends CustomPainter {
  final Animation<double> progress;
  final Color accent;
  MessageJumpFrame(this.progress, this.accent) : super(repaint: progress);

  double get intensity {
    final t = progress.value * 3;
    final phase = t - t.floor();
    return Curves.easeInOut.transform(1 - (phase * 2 - 1).abs());
  }

  @override
  void paint(Canvas canvas, Size size) {
    final v = intensity;
    if (v == 0 || size.shortestSide < 4) return;
    final frame = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1.5),
      Radius.circular(size.shortestSide.clamp(0, 36) / 2),
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = accent.withValues(alpha: .78 * v)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawRRect(frame, stroke);
    stroke
      ..maskFilter = null
      ..strokeWidth = 2.5
      ..color = accent.withValues(alpha: v);
    canvas.drawRRect(frame, stroke);
  }

  @override
  bool shouldRepaint(MessageJumpFrame old) =>
      progress != old.progress || accent != old.accent;

  @override
  bool? hitTest(Offset position) => false;
}

class MessageRow extends StatelessWidget {
  final Session session;
  final Json message;
  final Widget content;
  final Widget? reactions;
  final bool selected, showSender, log;
  final ValueChanged<int>? onOriginal;
  final VoidCallback? onPhoto;
  final GlobalKey? frameKey;
  final Animation<double>? jumpProgress;
  final double? mediaHeight;
  const MessageRow(
    this.session,
    this.message,
    this.content, {
    super.key,
    this.reactions,
    this.onOriginal,
    this.frameKey,
    this.jumpProgress,
    this.mediaHeight,
    this.onPhoto,
    this.selected = false,
    this.showSender = true,
    this.log = false,
  });
  @override
  Widget build(BuildContext c) {
    final m = message;
    final own = m['is_outgoing'] == true && !log;
    final id = m['chat_id'];
    final layer = session.preferences.options['blitzLayers-$id']?['layers']?['bubble'];
    final who = m['sender_id'] as Json?;
    final sender = who == null ? null : session.sender(who);
    if (!log && m['content']?['@type'] == 'messagePinMessage') {
      final actor =
          sender ??
          (who?['user_id'] != null && who?['user_id'] == session.me?['id']
              ? session.me
              : null);
      final handle = actor == null ? null : username(actor);
      final author = handle != null && handle.isNotEmpty
          ? '@$handle'
          : display(actor).trim();
      final text = author.isEmpty
          ? tr(c, 'Eine Nachricht wurde angeheftet.', 'A message was pinned.')
          : tr(
              c,
              '$author hat eine Nachricht angeheftet.',
              '$author pinned a message.',
            );
      final target = m['content']['message_id'];
      return Center(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: selected || onOriginal == null
              ? null
              : () {
                  if (target is int && target > 0) {
                    onOriginal!(target);
                  } else {
                    ScaffoldMessenger.of(c).showSnackBar(
                      SnackBar(
                        content: Text(
                          tr(
                            c,
                            'Nachricht nicht verfügbar',
                            'Message unavailable',
                          ),
                        ),
                      ),
                    );
                  }
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                shadows: [
                  Shadow(
                    color: Colors.black87,
                    offset: Offset(0, 1),
                    blurRadius: 1,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final label = accountLabel(c, session, sender);
    final show = !own && showSender && who != null;
    final scale = emojiSize(m["content"]);
    final hasCaption =
        (sender?['type']?['@type'] == 'userTypeBot' &&
            m['content']['@type'] == 'messageText') ||
        (m['content']['caption']?['text'] ?? '').isNotEmpty ||
        (m['content']['link_preview'] != null &&
            (m['content']['text']?['text'] ?? '').isNotEmpty);
    final size = MediaQuery.sizeOf(c);
    final inline = m['reply_markup']?['@type'] == 'replyMarkupInlineKeyboard';
    final card = muvyCard(session, m);
    var photoWidth = size.width * .88;
    final regularPhoto = !log && !inline && !card &&
        m['content']['@type'] == 'messagePhoto' &&
        m['content']['has_spoiler'] != true &&
        m['content']['is_secret'] != true && !timedMedia(m);
    double? photoLimit;
    if (hasCaption || m['content']['@type'] == 'messagePhoto') {
      final sizes =
          (m['content']['photo']?['sizes'] as List? ?? [])
              .whereType<Json>()
              .toList()
            ..sort(
              (a, b) => (a['width'] as int? ?? 0).compareTo(b['width'] ?? 0),
            );
      final full = sizes.lastOrNull;
      final num w = full?['width'] ?? 0, h = full?['height'] ?? 0;
      if (w > 0 && h > 0 && w / h >= 1.65) {
        photoWidth = size.width * .74;
      } else if (w > 0 && h > w) {
        photoWidth =
            photoWidth.clamp(0.0, size.height * .83 * w / h) *
            photoScale(w, h) *
            (h >= 480 ? 0.8 : 1.0);
        if (hasCaption) {
          photoWidth = photoWidth.clamp(size.width * .61, size.width * .88);
        }
      }
      if (regularPhoto && w > 0 && h > 0) {
        final factor = photoScale(w, h) * (h >= 480 && h > w ? 0.8 : 1.0);
        photoLimit = (size.width * .88 * factor)
            .clamp(0.0, size.height * .83 * factor * w / h);
      }
      if ((inline || card) && w > 0 && h > 0) {
        final factor = photoScale(w, h) * (h >= 480 && h > w ? 0.8 : 1.0);
        final max = size.width * .88 * factor;
        final base = photoWidth
            .clamp(0.0, max)
            .clamp(0.0, size.height * .83 * factor * w / h);
        photoWidth = (base * (card ? 1.05 : .84)).clamp(0.0, size.width * .94);
      }
    }
    final body = scale == null
        ? content
        : scale == 64
        ? MessageEmoji(
            session,
            summary(m),
            scale,
            animation: m['content']['animated_emoji'],
            key: ValueKey((m['chat_id'], m['id'], summary(m))),
          )
        : Text(summary(m), style: TextStyle(fontSize: scale, height: 1.16));
    final data = m['content'] as Json;
    final type = data['@type'];
    final compact =
        !log &&
        const {
          'messageSticker',
          'messageAnimation',
          'messageVideo',
          'messagePhoto',
        }.contains(type);
    final caption =
        compact &&
        (data['caption']?['text'] as String? ?? '').trim().isNotEmpty;
    final sticker = type == 'messageSticker';
    final gif = type == 'messageAnimation';
    final video = type == 'messageVideo';
    final Json? details = sticker
        ? data['sticker']
        : gif
        ? data['animation']
        : video
        ? data['video']
        : null;
    final num width = details?['width'] ?? 0, height = details?['height'] ?? 0;
    final aspect = width > 0 && height > 0
        ? width / height
        : video
        ? 16 / 9
        : 1.0;
    final videoPreview = video && compact && data['has_spoiler'] != true &&
        data['is_secret'] != true && !timedMedia(m);
    final videoScale = videoPreview ? 1.10 : 1.0;
    final maxHeight = sticker
        ? 140.0
        : gif
        ? _chatGifHeight
        : (mediaHeight ?? size.height * .35).clamp(48.0, double.infinity) * videoScale;
    final maxWidth = sticker
        ? 140.0
        : gif
        ? _chatGifWidth
        : size.width * .75 * videoScale;
    final previewWidth = (maxHeight * aspect).clamp(0.0, maxWidth).toDouble();
    Widget displayMedia(Widget child) {
      if (!compact ||
          details == null ||
          data['has_spoiler'] == true ||
          data['is_secret'] == true || timedMedia(m)) {
        return child;
      }
      return SizedBox(
        key: const ValueKey('compact-preview'),
        width: previewWidth,
        child: AspectRatio(
          aspectRatio: aspect,
          child: gif
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    child,
                    const Positioned(
                      left: 4,
                      top: 4,
                      child: IgnorePointer(
                        child: Text(
                          'GIF',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 3),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : child,
        ),
      );
    }

    final stamp = Row(
      textDirection: TextDirection.ltr,
      mainAxisAlignment: MainAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            ((m['edit_date'] ?? 0) > 0
                    ? tr(c, 'Bearbeitet · ', 'Edited · ')
                    : '') +
                clock(c, m['date']),
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 10),
          ),
        ),
        if (own) Delivery(m, session.chats[m['chat_id']]),
      ],
    );
    // A reply or sender line can be wider than the message. Give the
    // metadata the same width without stretching short texts to the screen.
    final fitText =
        !inline &&
        m['content']['@type'] == 'messageText' &&
        m['content']['link_preview'] == null;
    Widget fitMessage(Widget child) {
      if (fitText) return IntrinsicWidth(child: child);
      if (photoLimit != null) {
        // Scale the previous image bounds, after reserving the sender column.
        return LayoutBuilder(builder: (_, bounds) {
          final base = photoLimit!.clamp(0.0, bounds.maxWidth);
          return SizedBox(width: base * .84 * 1.15, child: child);
        });
      }
      if (gif && caption && width > 0 && height > 0) {
        return SizedBox(width: previewWidth, child: child);
      }
      return child;
    }
    final time = Align(alignment: Alignment.bottomRight, child: stamp);
    final Widget footer;
    if (compact) {
      final meta = LayoutBuilder(
        builder: (c, b) {
          if (b.maxWidth < 145) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [?reactions, time],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: reactions ?? const SizedBox.shrink()),
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: b.maxWidth * .52),
                child: stamp,
              ),
            ],
          );
        },
      );
      footer = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [if (caption) body, if (reactions == null) time else meta],
      );
    } else if (reactions == null) {
      final bounded = fitText || hasCaption || inline;
      footer = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: bounded ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [body, bounded ? time : stamp],
      );
    } else {
      footer = IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            body,
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: reactions!),
                const SizedBox(width: 5),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: size.width * .34),
                  child: stamp,
                ),
              ],
            ),
          ],
        ),
      );
    }
    final admin = session.administrators[m['chat_id']]?[who?['user_id']];
    final custom = (admin?['custom_title'] as String? ?? '').trim();
    final tag = custom.isNotEmpty
        ? custom
        : admin != null
        ? (admin['is_owner'] == true ? tr(c, 'Inhaber', 'Owner') : 'Admin')
        : [m['sender_tag'], m['author_signature']]
                  .whereType<String>()
                  .where((s) => s.isNotEmpty && s != label)
                  .firstOrNull ??
              '';
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: switch (session.preferences.options['density']) {
          'spacious' => 4,
          'normal' => 2,
          _ => 1,
        },
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: own
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (show)
            Padding(
              padding: const EdgeInsets.only(right: 5),
              child: GestureDetector(
                onTap: () => showUser(c, session, who),
                child: Avatar(session, sender, size: 30),
              ),
            ),
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: inline && compact && details != null
                    ? previewWidth
                    : m['content']['@type'] == 'messagePhoto'
                    ? photoWidth
                    : gif && compact
                    ? _chatGifWidth
                    : size.width * .76 * videoScale,
              ),
              child: CustomPaint(
                key: frameKey,
                foregroundPainter: jumpProgress == null
                    ? null
                    : MessageJumpFrame(jumpProgress!, Theme.of(c).colorScheme.primary),
                child: Bubble(
                id is int &&
                        (session.preferences.options.containsKey('roomOverrides-$id') ||
                            layer?['locked'] == true ||
                            !own && layer?['value'] != null)
                    ? session.preferences.forChat(id)
                    : session.preferences,
                own,
                fitMessage(
                  Column(
                    crossAxisAlignment: fitText || inline
                        ? CrossAxisAlignment.stretch
                        : compact && own
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (show)
                        GestureDetector(
                          onTap: () => showUser(c, session, who),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                flex: 3,
                                child: Text(
                                  label.isNotEmpty ? label : '…',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: senderColor(
                                      c,
                                      who['user_id'] ?? who['chat_id'] ?? 0,
                                    ),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (tag.isNotEmpty && tag != label)
                                Flexible(
                                  flex: 2,
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 9),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        color: Theme.of(c).colorScheme.primary
                                            .withValues(alpha: .14),
                                      ),
                                      child: Text(
                                        tag,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: admin == null
                                              ? FontWeight.w400
                                              : FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      if (m['reply_to']?['@type'] == 'messageReplyToStory')
                        _StoryQuote(
                          session,
                          m['reply_to'],
                          key: ValueKey((
                            m['reply_to']['story_poster_chat_id'],
                            m['reply_to']['story_id'],
                          )),
                        ),
                      if (m['reply_to']?['@type'] == 'messageReplyToMessage')
                        Quote(
                          session,
                          m,
                          onOriginal: onOriginal,
                          key: ValueKey(m['reply_to']['message_id']),
                        ),
                      displayMedia(
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: videoPreview ? maxWidth : gif && compact
                                ? _chatGifWidth
                                : MediaQuery.sizeOf(c).width *
                                    (m['content']['@type'] == 'messagePhoto'
                                        ? .88
                                        : .75),
                            maxHeight: videoPreview ? maxHeight : m['content']['@type'] == 'messagePhoto'
                                ? MediaQuery.sizeOf(c).height * .83
                                : const {
                                    'messagePhoto',
                                    'messageVideo',
                                    'messageVideoNote',
                                  }.contains(m['content']['@type'])
                                ? (mediaHeight ??
                                          MediaQuery.sizeOf(c).height * .35)
                                      .clamp(48.0, double.infinity)
                                : double.infinity,
                          ),
                          child: MediaPart(
                            session,
                            m['content'],
                            key: ValueKey(m['content']),
                            message: m,
                            sizedPhoto: photoLimit != null,
                            onPhoto: onPhoto,
                          ),
                        ),
                      ),
                      if (compact)
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: inline || photoLimit != null
                                ? double.infinity
                                : details == null
                                ? photoWidth * (card ? 1 : .84)
                                : previewWidth.clamp(
                                    caption
                                        ? 160.0
                                        : reactions != null
                                        ? 145.0
                                        : 105.0,
                                    size.width.clamp(160.0, double.infinity),
                                  ),
                          ),
                          child: caption
                              ? CaptionSurface(
                                  session.preferences.forChat(m['chat_id']),
                                  own,
                                  footer,
                                  expand: inline || photoLimit != null,
                                  bare: gif,
                                )
                              : footer,
                        )
                      else if (hasCaption)
                        CaptionSurface(
                          session.preferences.forChat(m['chat_id']),
                          own,
                          footer,
                          expand:
                              m["content"]["@type"] != "messageText" ||
                              m["content"]["link_preview"] != null,
                        )
                      else
                        footer,
                      if (type == 'messagePoll' ||
                          m['reply_markup']?['@type'] ==
                              'replyMarkupInlineKeyboard')
                        MessageActions(
                          session,
                          m,
                          key: ValueKey((
                            m['chat_id'],
                            m['id'],
                            m['content']?['poll']?['id'],
                          )),
                        ),
                    ],
                  ),
                ),
                message: true,
                bare:
                    compact ||
                    hasCaption ||
                    scale != null ||
                    m['content']['@type'] == 'messagePhoto' ||
                    const {
                      'messageSticker',
                      'messageDice',
                      'messageAnimatedEmoji',
                      'messageAnimation',
                    }.contains(m['content']['@type']),
                selected: selected,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String lastStamp(BuildContext c, int? seconds, {DateTime? now}) {
  if (seconds == null || seconds <= 0) return '';
  final d = AppTime.local(DateTime.fromMillisecondsSinceEpoch(seconds * 1000));
  DateTime calendar(DateTime t) => DateTime.utc(t.year, t.month, t.day);
  final days = calendar(AppTime.local(now ?? DateTime.now())).difference(calendar(d)).inDays;
  if (days == 0) return clock(c, seconds);
  if (days > 0 && days < 7) {
    return tr(
      c,
      'Mo Di Mi Do Fr Sa So',
      'Mon Tue Wed Thu Fri Sat Sun',
    ).split(' ')[d.weekday - 1];
  }
  return AppTime.date(d,fallback:MaterialLocalizations.of(c).formatShortDate(d));
}

class Delivery extends StatelessWidget {
  final Json message;
  final Json? chat;
  const Delivery(this.message, this.chat, {super.key});
  @override
  Widget build(BuildContext c) {
    final id = message['id'], boundary = chat?['last_read_outbox_message_id'];
    final read =
        id is int &&
        id > 0 &&
        boundary is int &&
        boundary >= id &&
        chat?['type']?['is_channel'] != true;
    final (icon, color, label) = switch (message['sending_state']?['@type']) {
      'messageSendingStateFailed' => (
        Icons.error_outline,
        Colors.red,
        tr(c, 'Fehlgeschlagen', 'Failed'),
      ),
      null when read => (
        Icons.done_all,
        const Color(0xff087aff),
        tr(c, 'Gelesen', 'Read'),
      ),
      null => (Icons.done, const Color(0xff828995), tr(c, 'Gesendet', 'Sent')),
      _ => (
        Icons.schedule,
        const Color(0xff828995),
        tr(c, 'Wird gesendet', 'Sending'),
      ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Icon(
        icon,
        size: 16,
        color: color,
        semanticLabel: label,
        shadows: const [],
      ),
    );
  }
}

bool muvyCard(Session s, Json? message) {
  if (message == null || message['content']?['@type'] != 'messagePhoto') {
    return false;
  }
  final u =
      s.users[message['via_bot_user_id']] ??
      s.users[message['sender_id']?['user_id']];
  if (u?['type']?['@type'] != 'userTypeBot') return false;
  final names = [
    u?['first_name'],
    ...?u?['usernames']?['active_usernames'] as List?,
  ];
  if (!names.any(
    (n) => RegExp(
      r'^muvy(?:bot|_bot|\b)',
      caseSensitive: false,
    ).hasMatch(n.toString()),
  )) {
    return false;
  }
  final text = [
    message['content']['caption']?['text'],
    for (final row in message['reply_markup']?['rows'] ?? [])
      for (final button in row) button['text'],
  ].join(' ');
  return RegExp(
    r'\b(filmkarte|serienkarte|imdb|tmdb|themoviedb|staffel|laufzeit|erscheinungsjahr|film des tages|serie des tages)\b',
    caseSensitive: false,
  ).hasMatch(text);
}

Widget diceMessage(Session s, Json data) {
  final finalState = data['final_state'];
  final parts = finalState ?? data['initial_state'];
  final value = data['value'] ?? 0;
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (parts is Json)
        SizedBox.square(
          dimension: 120,
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (final k in [
                'sticker',
                'background',
                'left_reel',
                'center_reel',
                'right_reel',
                'lever',
              ])
                if (parts[k] is Json)
                  StickerTile(
                    s,
                    parts[k],
                    once: finalState != null,
                    key: ValueKey((k, value)),
                  ),
            ],
          ),
        ),
      Text('${data['emoji']}${value > 0 ? ' $value' : ''}'),
    ],
  );
}

Future<void> openReceived(BuildContext c, Session s, Json sticker) async {
  final id = sticker['set_id'];
  Json? pack;
  if (id != null && id != 0 && id != '0') {
    try {
      pack = await s.api.call('getStickerSet', {'set_id': id});
    } catch (_) {}
  }
  if (!c.mounted) return;
  final items =
      (pack?['stickers'] as List?)?.whereType<Json>().toList() ?? [sticker];
  bool installed =
      pack?['is_installed'] == true && pack?['is_archived'] != true;
  bool busy = false;
  await Navigator.push<void>(
    c,
    MaterialPageRoute(
      builder: (context) => StatefulBuilder(
        builder: (c, update) => Scaffold(
          appBar: AppBar(title: Text(pack?['title'] ?? 'Sticker')),
          body: SafeArea(
            child: Column(
              children: [
                if (pack != null && !installed)
                  Glass(
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => s.guard(() async {
                              update(() => busy = true);
                              try {
                                await s.api.call('changeStickerSet', {
                                  'set_id': id,
                                  'is_installed': true,
                                  'is_archived': false,
                                });
                                installed = true;
                              } finally {
                                if (c.mounted) update(() => busy = false);
                              }
                            }),
                      child: const Text('Stickerpaket hinzufügen'),
                    ),
                  ),
                const Text('Antippen, um zu Lieblingsstickern hinzuzufügen'),
                Expanded(
                  child: GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 112,
                        ),
                    itemCount: items.length,
                    itemBuilder: (c, i) => GestureDetector(
                      onTap: () => s.guard(
                        () => toggleMedia(c, s, items[i], false, onlyAdd: true),
                      ),
                      child: StickerTile(s, items[i]),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _StoryQuote extends StatefulWidget {
  final Session s;
  final Json ref;
  const _StoryQuote(this.s, this.ref, {super.key});
  @override
  State<_StoryQuote> createState() => _StoryQuoteState();
}

class _StoryQuoteState extends State<_StoryQuote> {
  late final int id = widget.ref['story_poster_chat_id'],
      story = widget.ref['story_id'];
  late final data = widget.s.api.call('getStory', {
    'story_poster_chat_id': id,
    'story_id': story,
    'only_local': false,
  });
  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: data,
    builder: (c, snap) {
      final m = snap.data?['content'];
      final file = m == null
          ? null
          : m['photo'] != null
          ? best(m['photo'])
          : m['video']?['thumbnail']?['file'];
      final expiry = snap.data?['expire_date'];
      final expired =
          expiry is int &&
          expiry > 0 &&
          expiry <= DateTime.now().millisecondsSinceEpoch ~/ 1000;
      return GestureDetector(
        onTap: () {
          if (expired || !snap.hasData) {
            ScaffoldMessenger.of(c).showSnackBar(
              const SnackBar(
                content: Text('Story abgelaufen oder derzeit nicht verfügbar.'),
              ),
            );
            return;
          }
          Navigator.push(
            c,
            MaterialPageRoute(
              builder: (_) => Stories(
                widget.s,
                false,
                poster: id,
                direct: true,
                playlist: [id],
                startStory: story,
              ),
            ),
          );
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!expired && file is Json)
              Padding(
                padding: const EdgeInsets.only(right: 5),
                child: RemoteImage(widget.s, file, size: 34),
              ),
            Flexible(
              child: Text(
                expired || snap.hasError
                    ? 'Story nicht verfügbar'
                    : id == widget.s.me?['id']
                    ? 'Deine Story'
                    : 'Story',
                style: TextStyle(
                  color: Theme.of(c).colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
