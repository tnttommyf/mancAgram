import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'session.dart';

// Separate public feed. The future service must derive the account from a
// verified identity and check group membership and publishing rights itself.
// No Telegram credentials, arbitrary sender IDs or client-side expiry policy.
enum StoryAsset { photo, video }

typedef PublicGroupStory = ({
  String id,
  int group,
  String name,
  Uri? avatar,
  StoryAsset kind,
  Uri media,
  DateTime published,
  DateTime expires,
  int views,
  Map<String, int> reactions,
});
typedef GroupViewer = ({
  String name,
  Uri? avatar,
  DateTime seen,
  String? reaction,
});

abstract interface class GroupStoryService {
  static const lifetime = Duration(hours: 24);
  Future<List<PublicGroupStory>> publicFeed({String? cursor});
  Future<PublicGroupStory> publish(
    int group,
    StoryAsset kind,
    Stream<List<int>> sanitized,
  );
  Future<void> delete(String id);
  Future<void> viewed(String id);
  Future<void> subscribe(int group, bool enabled);
  Future<void> react(String id, String? emoji);
  Future<List<GroupViewer>> viewers(String id, {String? cursor});
}

class GroupStoryPanel extends StatelessWidget {
  final Session s;
  final int chat;
  const GroupStoryPanel(this.s, this.chat, {super.key});
  @override
  Widget build(BuildContext c) => Glass(
    ListTile(
      leading: Avatar(s, s.chats[chat], size: 34),
      title: Text(
        tr(c, 'mancAgram · Story hinzufügen', 'mancAgram · Add story'),
      ),
      subtitle: Text(
        tr(
          c,
          'Blitz nicht verbunden · Öffentliche Gruppen-Stories sind noch nicht verfügbar.',
          'Public group stories are not available yet.',
        ),
      ),
      trailing: const Icon(Icons.add_photo_alternate_outlined),
      enabled: false,
    ),
  );
}
