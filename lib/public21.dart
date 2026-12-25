import 'update_owner.dart';
import 'profile_share.dart';
import 'app_information.dart';

import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'composer.dart' show formatted;
import 'glass.dart';
import 'group.dart' show owner, manager;
import 'own.dart' show managed;
import 'profile_parts.dart';
import 'session.dart';
import 'telegram.dart';

// Local navigation gate only. No dashboard data is authorized by this check.
bool dashboardAllowed(Session s) =>
    s.initialized &&
    sha256.convert(utf8.encode('owner21:${s.me?['id']}')).toString() ==
        '5c9a62d340a5224773ff5187b99d38137c86ec569a412053fab4d20edf956ca5';
typedef GroupLook = ({String profile, String frame, int tint});
typedef Statistics = ({
  int? downloads,
  int activations,
  int ios,
  int android,
  int today,
  int active,
  Map<String, int> versions,
  Map<DateTime, int> trend,
  int optIns,
});

// The service authenticates independently and verifies creator status on every write.
abstract interface class PublicService {
  Future<GroupLook?> published(int group);
  Future<void> publish(int group, GroupLook design);
  Future<Statistics> ownerStats();
}

class OwnerPanel extends StatelessWidget {
  final Session s;
  const OwnerPanel(this.s, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: s,
    builder: (c, _) => Scaffold(
      appBar: AppBar(title: const Text('Owner Dashboard')),
      body: dashboardAllowed(s)
          ? ListView(
              padding: const EdgeInsets.all(14),
              children: [
                if (connected)
                  _OwnerStatus(s)
                else ...[
                  Glass(
                    ListTile(
                      leading: const Icon(Icons.cloud_off),
                      title: Text(
                        tr(c, 'Blitz nicht verbunden', 'Blitz disconnected'),
                      ),
                    ),
                  ),
                  for (final row in [
                    ('Downloads', 'Downloads'),
                    ('iOS · Android', 'iOS · Android'),
                  ])
                    Glass(
                      ListTile(
                        leading: const Icon(Icons.insights),
                        title: Text(tr(c, row.$1, row.$2)),
                        trailing: const Text('—'),
                      ),
                    ),
                ],
                const AppInformation(owner: true),
              ],
            )
          : const SizedBox.shrink(),
    ),
  );
}

const frames = {
  'Cinema Luxury': 0xffe6bc76,
  'Metallic Blue': 0xff63b9ff,
  'Black & Gold': 0xffffd477,
  'Silver Crystal': 0xffddecff,
  'Emerald Luxury': 0xff62e8bd,
  'Bordeaux Luxury': 0xffcf566e,
  'Rose Gold': 0xffefb7aa,
  'Mystic Glass': 0xffb29cf8,
};
Future<bool> verifyRole(Session s, int group, {bool creator = true}) async {
  final id = s.me?['id'];
  if (id == null) return false;
  final m = await s.api.call('getChatMember', {
    'chat_id': group,
    'member_id': user(id),
  });
  return s.me?['id'] == id && (creator ? owner : manager)(m['status']);
}

class PublicGroups extends StatelessWidget {
  final Session s;
  const PublicGroups(this.s, {super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: Text(tr(c, 'Gruppen', 'Groups'))),
    body: ListenableBuilder(
      listenable: s,
      builder: (c, _) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            tr(
              c,
              connected ? 'Öffentliche Gruppenprofile · Nur für Inhaber' : 'Öffentliche Gruppenprofile · Nur lokale Entwürfe. Blitz ist noch nicht verbunden.',
              connected ? 'Public group profiles · Owners only' : 'Public group profiles · Local drafts only. Blitz disconnected.',
            ),
          ),
          for (final (chat, _) in managed(s, true))
            Glass(
              ListTile(
                leading: Avatar(s, chat),
                title: Text(display(chat)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => s.guard(() async {
                  if (!await verifyRole(s, chat['id'])) {
                    throw StateError('Owner required');
                  }
                  final t = chat['type'], gid = t['supergroup_id'];
                  final info = await s.api.call(
                    gid != null
                        ? 'getSupergroupFullInfo'
                        : 'getBasicGroupFullInfo',
                    gid != null
                        ? {'supergroup_id': gid}
                        : {'basic_group_id': t['basic_group_id']},
                  );
                  if (c.mounted) {
                    Navigator.push(
                      c,
                      MaterialPageRoute(
                        builder: (_) =>
                            LookEditor(s, chat, info['description'] ?? ''),
                      ),
                    );
                  }
                }),
              ),
            ),
        ],
      ),
    ),
  );
}

class LookEditor extends StatefulWidget {
  final Session s;
  final Json chat;
  final String description;
  const LookEditor(this.s, this.chat, this.description, {super.key});
  @override
  State<LookEditor> createState() => _LookEditor();
}

class _LookEditor extends State<LookEditor> {
  late final s = widget.s;
  late final id = widget.chat['id'];
  late final key = 'publicDraft-$id';
  late final Json draft = s.preferences.options[key] ?? <String, dynamic>{};
  late String frame = draft['frame'] ?? 'Cinema Luxury',
      profile = draft['profile'] ?? 'Metallic Blue';
  late int tint = draft['tint'] ?? frames[profile]!;
  String? translated;
  @override
  Widget build(BuildContext c) {
    final desc = widget.description;
    Widget choose(String label, String current, ValueChanged<String> change) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final k in frames.keys)
                    ChoiceChip(
                      label: Text(k),
                      selected: current == k,
                      onSelected: (_) => change(k),
                    ),
                ],
              ),
            ),
          ],
        );
    return Scaffold(
      appBar: AppBar(title: Text(display(widget.chat))),
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: RadialGradient(
                radius: 1,
                colors: [
                  Color(tint).withValues(alpha: .58),
                  const Color(0xff06101b),
                ],
              ),
              border: Border.all(color: Color(frames[profile]!)),
            ),
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Avatar(s, widget.chat, size: 76),
                Text(
                  display(widget.chat),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                CustomPaint(
                  painter: FilmBorder(frame),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(17, 5, 17, 48),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            SizedBox(width: frame == 'Cinema Luxury' ? 24 : 0),
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                  horizontal: 3,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Color(frames[frame]!),
                                    width: 1.2,
                                  ),
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xff28547a),
                                      Color(0xff020915),
                                      Color(0xff0a213c),
                                    ],
                                  ),
                                ),
                                child: Text(
                                  tr(
                                    c,
                                    'Gruppenbeschreibung',
                                    'Group description',
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                            if (desc.isNotEmpty) ...[
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                color: Colors.white,
                                icon: const Icon(Icons.copy, size: 18),
                                onPressed: () => copyValue(c, desc),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                color: Colors.white,
                                icon: const Icon(Icons.translate, size: 18),
                                onPressed: () => s.guard(() async {
                                  final v = translated == null
                                      ? (await s.api.call('translateText', {
                                          'text': formatted(desc),
                                          'to_language_code':
                                              Localizations.localeOf(c)
                                                  .languageCode,
                                          'tone': '',
                                        }))['text']
                                      : null;
                                  if (mounted) setState(() => translated = v);
                                }),
                              ),
                            ],
                          ],
                        ),
                        LinkedText(
                          s,
                          translated ?? desc,
                          alignment: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            height: 1.45,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          choose(
            tr(c, 'Profilrahmen', 'Profile frame'),
            profile,
            (v) => setState(() {
              profile = v;
              tint = frames[v]!;
            }),
          ),
          choose(
            tr(c, 'Beschreibungsrahmen', 'Description frame'),
            frame,
            (v) => setState(() => frame = v),
          ),
          Text(tr(c, 'Glasfarbe', 'Glass tint')),
          Wrap(
            children: [
              for (final color in frames.values)
                IconButton(
                  onPressed: () => setState(() => tint = color),
                  icon: Icon(
                    tint == color ? Icons.check_circle : Icons.circle,
                    color: Color(color),
                  ),
                ),
            ],
          ),
          if (connected)
            Glass(
              ListTile(
                leading: const Icon(Icons.public),
                title: Text(
                  tr(
                    c,
                    'Gruppendesign veröffentlichen',
                    'Publish group design',
                  ),
                ),
                onTap: () => s.guard(() async {
                  final service = ProfileShare(s);
                  if (!await profileAccess(c, service)) return;
                  if (!await verifyRole(s, id)) {
                    throw StateError('Owner required');
                  }
                  await service.api('PUT', '/v1/groups/$id/design', {
                    'frame': frame,
                    'profile': profile,
                    'tint': tint,
                  });
                  if (c.mounted) Navigator.pop(c);
                }),
              ),
            ),
          Glass(
            ListTile(
              leading: const Icon(Icons.save_outlined),
              title: Text(tr(c, 'Entwurf lokal speichern', 'Save local draft')),
              subtitle: connected
                  ? null
                  : Text(tr(c, 'Blitz nicht verbunden', 'Blitz disconnected')),
              onTap: () => s.guard(() async {
                if (!await verifyRole(s, id)) {
                  throw StateError('Owner required');
                }
                s.preferences.set(key, {
                  'profile': profile,
                  'frame': frame,
                  'tint': tint,
                });
                await s.preferences.pending;
                if (s.preferences.failed) throw StateError('Storage');
                if (c.mounted) Navigator.pop(c);
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class FilmBorder extends CustomPainter {
  final String style;
  const FilmBorder(this.style);
  @override
  bool shouldRepaint(FilmBorder old) => style != old.style;
  @override
  void paint(Canvas c, Size size) {
    final w = size.width,
        h = size.height,
        rect = Offset.zero & size,
        accent = Color(frames[style]!);
    final cinema = style == 'Cinema Luxury';
    final p = Paint();
    final edge = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        accent,
        Colors.white,
        cinema ? const Color(0xff1378c5) : accent,
        accent,
        Colors.white,
        accent,
      ],
    ).createShader(rect);
    final box = RRect.fromRectAndRadius(
      rect.deflate(2),
      const Radius.circular(19),
    );
    c.drawRRect(
      box,
      p
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            cinema ? const Color(0xff072341) : accent.withValues(alpha: .3),
            const Color(0xff030a13),
            const Color(0xff06243c),
          ],
        ).createShader(rect),
    );
    c.drawRRect(
      box,
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..shader = edge,
    );
    if (!cinema) return;
    c.save();
    c.clipRRect(box);
    final rail = box.deflate(3);
    c.drawRRect(
      rail,
      p
        ..strokeWidth = 1
        ..shader = const LinearGradient(
          colors: [
            Color(0xff49b8ff),
            Color(0xff172d51),
            Color(0xfff9d197),
            Color(0xff2870a6),
          ],
        ).createShader(rect),
    );
    for (final x in [.24, .64, .78]) {
      final a = Offset(w * x, 5);
      c.drawOval(
        Rect.fromCenter(center: a, width: 90, height: 14),
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xb063cbff), Color(0x001697fa)],
          ).createShader(Rect.fromCircle(center: a, radius: 36)),
      );
      c.drawLine(
        a.translate(-17, 0),
        a.translate(17, 0),
        Paint()
          ..color = Colors.white70
          ..strokeWidth = .7,
      );
    }

    void strip(double x, double y, double length, double amp) {
      Offset point(double t) =>
          Offset(x + length * t, y + amp * math.sin(2 * math.pi * t));
      final path = Path()..moveTo(x, y);
      for (int i = 1; i <= 80; i++) {
        final a = point(i / 80);
        path.lineTo(a.dx, a.dy);
      }
      c.drawPath(
        path,
        p
          ..style = PaintingStyle.stroke
          ..shader = edge
          ..strokeWidth = 13,
      );
      c.drawPath(
        path,
        p
          ..shader = null
          ..color = const Color(0xff121622)
          ..strokeWidth = 10,
      );
      for (int i = 0; i < length / 5; i++) {
        final a = point(i * 5 / length);
        for (final d in [-4.0, 4.0]) {
          c.drawRect(
            Rect.fromCenter(center: a + Offset(0, d), width: 2.6, height: 1.7),
            p
              ..style = PaintingStyle.fill
              ..color = accent,
          );
        }
        if (i % 3 == 0) {
          c.drawLine(
            a.translate(0, -4),
            a.translate(0, 4),
            p..strokeWidth = .7,
          );
        }
      }
    }

    strip(0, h - 14, w, 8);
    c.save();
    c.translate(-8, 44);
    c.rotate(-.53);
    strip(0, 0, w * .25, -5);
    c.restore();
    c.save();
    c.translate(30, h - 24);
    c.scale(1.16);
    c.rotate(-.14);
    for (int i = 0; i < 7; i++) {
      double at(int j) => -13 + j * 26 / 7;
      c.drawPath(
        Path()
          ..moveTo(at(i), -8)
          ..lineTo(at(i + 1), -8)
          ..lineTo(at(i + 1) * .7, 14)
          ..lineTo(at(i) * .7, 14)
          ..close(),
        p..color = i.isEven ? Colors.white : const Color(0xffac1922),
      );
    }
    for (int i = 0; i < 16; i++) {
      final a = Offset(
        (i % 6 - 2.5) * 4.4 + (i ~/ 6) * 1.3,
        -8 - (i ~/ 6) * 3.1,
      );
      c.drawCircle(
        a,
        3,
        p
          ..shader = RadialGradient(
            colors: [Colors.white, accent, const Color(0xff9a4810)],
          ).createShader(Rect.fromCircle(center: a, radius: 3.4)),
      );
    }
    c.restore();
    c.translate(w - 31, h - 25);
    c.rotate(-.63);
    c.scale(1.2, .85);
    c.drawCircle(
      Offset.zero,
      20,
      p
        ..shader = const LinearGradient(
          colors: [Colors.blueGrey, Colors.white, Colors.grey, Colors.white70],
        ).createShader(const Rect.fromLTRB(-18, -18, 18, 18)),
    );
    for (int i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      c.drawCircle(
        Offset(math.cos(a), math.sin(a)) * 12,
        4.3,
        p
          ..shader = null
          ..color = const Color(0xff0a1422),
      );
    }
    c.drawCircle(Offset.zero, 3, p);
    c.restore();
  }
}

class _OwnerStatus extends StatefulWidget {
  final Session s;
  const _OwnerStatus(this.s);
  @override
  State<_OwnerStatus> createState() => _OwnerState();
}

class _OwnerState extends State<_OwnerStatus> {
  late final service = ProfileShare(widget.s);
  late Future<Json>? request = service.allowed ? load() : null;
  Future<Json> load() async {
    final data = await service.api('GET', '/v1/owner');
    if (!dashboardAllowed(widget.s) ||
        data['viewer'] != service.viewer ||
        data['connected'] != true) {
      throw StateError('identity');
    }
    return data;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: request,
    builder: (c, s) {
      final stats =
          s.connectionState == ConnectionState.done &&
              service.allowed &&
              dashboardAllowed(widget.s)
          ? s.data
          : null;
      return Column(
        children: [
          Glass(
            ListTile(
              leading: Icon(stats == null ? Icons.cloud_off : Icons.cloud_done),
              title: Text(
                stats != null
                    ? tr(c, 'Blitz verbunden', 'Blitz connected')
                    : s.connectionState == ConnectionState.waiting
                    ? tr(c, 'Verbindung wird geprüft', 'Checking connection')
                    : tr(c, 'Blitz nicht verbunden', 'Blitz disconnected'),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: () async {
                  if (await profileAccess(c, service) && mounted) {
                    setState(() => request = load());
                  }
                },
              ),
            ),
          ),
          if (stats != null)
            Glass(
              ListTile(
                leading: const Icon(Icons.system_update_alt),
                title: const Text('Update-Verwaltung'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  c,
                  MaterialPageRoute(builder: (_) => UpdateOwner(service)),
                ),
              ),
            ),
          Glass(
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text('Downloads'),
              trailing: Text('${stats?['downloads'] ?? '—'}'),
            ),
          ),
          Glass(
            ListTile(
              leading: const Icon(Icons.insights),
              title: const Text('iOS · Android'),
              trailing: Text(
                "${stats?['ios'] ?? '—'} · ${stats?['android'] ?? '—'}",
              ),
            ),
          ),
        ],
      );
    },
  );
}
