import 'setting_branch.dart';
import 'gift_permissions.dart';
import 'app_style.dart';
import 'material24.dart';
import 'personal_design.dart';
import 'people.dart';
import 'group_voice.dart';
import 'account_options.dart';
import 'power_mode.dart';
import 'date_settings.dart';
import 'share_inbox.dart';
import 'pinned_cards.dart';
import 'standard_banner.dart';
import 'hub.dart';
import 'hub_audio.dart' show HubOverlay;
import 'rotation.dart';
import 'typefaces.dart';
import 'chat_dimensions.dart';
import 'updates.dart';

import 'chat_candidates.dart';
import 'chat_exit.dart';
import 'folder_picker.dart';
import 'own.dart' show StatusSticker;
import 'security_settings.dart';
import 'layers.dart';
import 'world.dart';
import 'glass_sheet.dart';
import 'catalog.dart';
import 'stories.dart' show StoryButton;
import 'global_search.dart';
import 'reaction_people.dart';
import 'profile_share.dart' show ProfileShare, ProfilePublisher, prepareConnect;
import 'lang21.dart';
import 'emoji_library.dart';
import 'popover.dart';
import 'news21.dart';

import 'new_chat.dart';
import 'requests.dart';
import 'mentions.dart';
import 'chat_options.dart';
import 'moderation.dart';
import 'chat_row.dart';
import 'gallery.dart' show Portraits, best, saveGallery;
import 'reply.dart';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageRoute;

import 'alerts.dart' hide seen;
import 'papers.dart';
import 'readers.dart';
import 'welcome.dart';
import 'home_button.dart';
import 'design_menu.dart';
import 'finish.dart';
import 'group_design.dart';
import 'voice.dart';

import 'dart:math' as math;

import 'designs.dart';
import 'skins.dart';
import 'glass.dart';
import 'boxing.dart';
import 'group.dart';
import 'chat_guard.dart';
import 'composer.dart';
import 'timeline.dart';
import 'timed_media.dart';

import 'app_information.dart';

import 'dart:async';
import 'dart:io' show File;

import 'creative_library.dart';

import 'package:flutter/services.dart';

import 'actions.dart';
import 'profile.dart';
import 'privacy.dart';
import 'profile_rules.dart';
import 'migration17.dart';
import 'login.dart';
import 'search.dart';

import 'package:material_ui/material_ui.dart';

import 'accounts.dart';
import 'change_phone.dart';
import 'appearance.dart';
import 'preferences.dart';
import 'session.dart';
import 'telegram.dart';

final accounts = Accounts();
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  final boot = _initializeApp();
  await Future.wait(approvedMaterials.values.map(materialImages.preload));
  runApp(MaterialResources(await boot));
}

Future<Widget> _initializeApp() async {
  await catalog.start();
  unawaited(catalog.refresh());
  await initArt();
  await initPlayback();
  await loadBanners();
  await clearLegacyGate((key) => Session.vault.delete(key: key));
  await startAlerts();
  await deviceProtection.restore();
  await accounts.restore();
  return ListenableBuilder(
      listenable: accounts,
      builder: (_, child) {
        final s = accounts.current;
        final p = s.preferences;
        AppTime.configure(p.options);
        final lang = p.options['lang'];
        p.personalPalette = PersonalArt.palette(s);
        final themes = appThemes(p);
        return MaterialApp(
          themeAnimationDuration: Duration.zero,
          navigatorKey: alertNav(s),
          key: ObjectKey(s),
          title: 'mancAgram',
          builder: (_, child) => BatteryWatch(p,DisplayScale(
            p,
            Finish.from(
              p,
              StyleSurface(AppStyle.selected(p), PersonalArt(s, ScheduleWatch(
                p,
                DeviceShield(
                  HubOverlay(
                    s,
                    VoiceDock(s,KeyboardDismiss(child: child!)),
                    key: ObjectKey(p),
                  ),
                ),
              )), account: s.initialized ? p : null),
            ),
          )),
          debugShowCheckedModeBanner: false,
          locale: lang == null ? null : appLocale(lang),
          supportedLocales: languages.keys.map(appLocale).toList(),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: themes.light,
          darkTheme: themes.dark,
          themeMode: !p.classic && p.options['styleList75'] == AppStyle.luxury.name
              ? ThemeMode.dark
              : ThemeMode.values.firstWhere(
            (m) => m.name == p.options['mode'],
            orElse: () => ThemeMode.system,
          ),
          home: WelcomeGate(s, const UpdateWatch(Home())),
        );
      },
  );
}

class KeyboardDismiss extends StatefulWidget {
  final Widget child;
  const KeyboardDismiss({required this.child, super.key});

  @override
  State<KeyboardDismiss> createState() => _KeyboardDismissState();
}

class _KeyboardDismissState extends State<KeyboardDismiss> {
  // The keyboard overlay sits above the Navigator. Only suppress its button
  // while a conversation is the current route, not on pages pushed above it.
  final _currentRooms = <_Room>{};

  void roomVisibility(_Room room, bool current) {
    final changed = current ? _currentRooms.add(room) : _currentRooms.remove(room);
    if (!changed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.viewInsetsOf(context).bottom;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (h > 0 && _currentRooms.isEmpty)
          Positioned(
            left: 8,
            bottom: h + 54,
            child: Material(
              type: MaterialType.transparency,
              child: Glass(
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  icon: Icon(
                    Icons.keyboard_arrow_down,
                    semanticLabel: tr(
                      context,
                      'Tastatur ausblenden',
                      'Hide keyboard',
                    ),
                  ),
                ),
                radius: 25,
              ),
            ),
          ),
      ],
    );
  }
}

String body(Json? m) => summary(m);
String name(Json user) => [
  user['first_name'],
  user['last_name'],
].whereType<String>().join(' ').trim();
Future<String?> ask(BuildContext c, String label, [String value = '']) async {
  return showDialog<String>(
    context: c,
    builder: (ctx) => GlassAlert(
      title: Text(label),
      content: TextFormField(
        initialValue: value,
        autofocus: true,
        onChanged: (v) => value = v,
        onFieldSubmitted: (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(tr(c, 'Abbrechen', 'Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, value.trim()),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

Future<bool> confirm(BuildContext c, String text) async =>
    await showDialog<bool>(
      context: c,
      builder: (ctx) => GlassAlert(
        title: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr(ctx, 'Abbrechen', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('OK'),
          ),
        ],
      ),
    ) ??
    false;
void accountMenu(BuildContext c, {bool settings = false}) => glassSheet(
  context: c,

  builder: (ctx) => accountChoices(c,ctx),
);
Widget accountChoices(BuildContext c, BuildContext? ctx) => SafeArea(
    child: ListenableBuilder(
      listenable: accounts,
      builder: (_, _) {
        final rows = <Widget>[
          for (final s in accounts.sessions.values)
            sheetOption(
              ListTile(
                selected: s == accounts.current,
                title: Text(
                  s.me == null
                      ? '${tr(c, "Konto", "Account")} ${s.slot + 1}'
                      : name(s.me!),
                ),
                leading: Badge(
                  isLabelVisible: s.unread > 0,
                  label: Text('${s.unread}'),
                  child: const Icon(Icons.person),
                ),
                onTap: () {
                  if(ctx!=null) Navigator.pop(ctx);
                  accounts.select(s.slot);
                },
                trailing: IconButton(
                  icon: const Icon(Icons.logout),
                  onPressed: () async {
                    if (!await confirm(
                      c,
                      tr(
                        c,
                        'Konto abmelden und lokale Daten entfernen?',
                        'Log out and remove local data?',
                      ),
                    )) {
                      return;
                    }
                    if (ctx!=null && ctx.mounted) Navigator.pop(ctx);
                    await accounts.current.guard(() => accounts.remove(s.slot));
                  },
                ),
              ),
            ),
          if (accounts.sessions.length < 6)
            sheetOption(
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(tr(c, 'Konto hinzufügen', 'Add account')),
                onTap: () {
                  if(ctx!=null) Navigator.pop(ctx);
                  accounts.select(
                    List.generate(
                      6,
                      (i) => i,
                    ).firstWhere((i) => !accounts.sessions.containsKey(i)),
                  );
                },
              ),
            ),
        ];
        return ctx == null
            ? Column(mainAxisSize: MainAxisSize.min, children: rows)
            : ListView(primary: false, shrinkWrap: true, children: rows);
      },
    ),
  );

bool canRemoveChat(Json chat, bool both, int? self) => both
    ? (chat['type']?['@type']) == 'chatTypePrivate' &&
          self != null &&
          chat['type']['user_id'] is int &&
          chat['type']['user_id'] != self &&
          chat['can_be_deleted_for_all_users'] == true
    : chat['can_be_deleted_only_for_self'] == true;

Future<bool?> chooseRemoval(BuildContext c, Json chat, int? self) =>
    glassSheet<bool>(
      context: c,
      builder: (d) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  "${tr(d, 'Chat löschen', 'Delete chat')} · ${chat['title']}",
                ),
                subtitle: Text(
                  tr(
                    d,
                    'Der gesamte Verlauf wird unwiderruflich gelöscht.',
                    'The entire history will be permanently deleted.',
                  ),
                ),
              ),
              for (final both in [false, true])
                if (canRemoveChat(chat, both, self))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Glass(
                      ListTile(
                        key: ValueKey('delete-chat-$both'),
                        leading: Icon(
                          both ? Icons.delete_forever : Icons.delete_outline,
                          color: Colors.redAccent,
                        ),
                        title: Text(
                          both
                              ? tr(d, 'Für beide löschen', 'Delete for both')
                              : tr(
                                  d,
                                  'Nur für mich löschen',
                                  'Delete only for me',
                                ),
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onTap: () => Navigator.pop(d, both),
                      ),
                    ),
                  ),
              Glass(
                ListTile(
                  leading: const Icon(Icons.close),
                  title: Text(tr(d, 'Abbrechen', 'Cancel')),
                  onTap: () => Navigator.pop(d),
                ),
              ),
            ],
          ),
        ),
      ),
    );

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _Home();
}

class _Home extends State<Home> {
  final publisher = ProfilePublisher();
  late final inbox = ShareInbox(session, context);
  Timer? storyCheck;
  final session = accounts.current;
  Preferences get prefs => session.preferences;
  int page = 1;
  Preferences? prepared;
  int homeRevision = 0;
  void returnHome() {
    setState(() {
      page = 1;
      selected = null;
      addAt=null;
      boxing = false;
      query = '';
      settingsQuery = '';
      homeRevision++;
    });
  }

  @override
  void initState() {
    super.initState();
    inbox.start();
    homeSignal.addListener(returnHome);
    storyCheck = Timer.periodic(
      const Duration(minutes: 5),
      (_) => checkGroupStories(session),
    );
  }

  @override
  void dispose() {
    pinTimeout?.cancel();
    storyCheck?.cancel();
    inbox.dispose();
    publisher.clear();
    homeSignal.removeListener(returnHome);
    super.dispose();
  }

  String query = '', settingsQuery = '';
  String? centre;
  bool get boxing => centre != null;
  set boxing(bool v) => centre = v ? 'boxing' : null;
  String? moving;
  List<String>? draftOrder;
  bool draggingFolder = false;
  final movingTab = GlobalKey();

  String? addAt;
  Folder? selected;
  Folder get folder =>
      prefs.folders.contains(selected) ? selected! : prefs.folders.first;
  void openDesigns() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => DesignMenu(session)),
  );
  void open(Json chat) => Navigator.push(context, roomRoute(session, chat));
  void private(int id) => session.guard(() async {
    final chat = await session.api.call('createPrivateChat', {'user_id': id});
    if (mounted) open(session.chats[chat['id']] ?? chat);
  });
  void saved() => private(session.me!['id']);
  Future<void> editFolder([Folder? existing]) async {
    final label = await ask(
      context,
      tr(context, 'Ordnername', 'Folder name'),
      existing?.title ?? '',
    );
    if (!mounted || label == null || label.isEmpty) return;
    if (existing == null) {
      setState(() {
        boxing = false;
        selected = prefs.add(label);
      });
    } else {
      final id = existing.telegramId;
      if (id != null) {
        final remote = await session.api.call('getChatFolder', {
          'chat_folder_id': id,
        });
        if (!mounted || !prefs.folders.contains(existing)) return;
        final result = await session.api.call('editChatFolder', {
          'chat_folder_id': id,
          'folder': {
            ...remote,
            'name': {
              '@type': 'chatFolderName',
              'text': {'@type': 'formattedText', 'text': label, 'entities': []},
              'animate_custom_emoji': false,
            },
          },
        });
        if (!mounted ||
            result['id'] != id ||
            !prefs.folders.contains(existing)) {
          return;
        }
      }
      existing.title = label;
      prefs.changed();
    }
  }

  final exiting = <int>{};
  Future<void> options(Json chat) async {
    final int id = chat['id'];
    if (!exiting.add(id)) return;
    try {
      await optionsFor(chat);
    } finally {
      exiting.remove(id);
    }
  }

  Future<void> optionsFor(Json chat) async {
    final int id = chat['id'];
    finishPin();
    final f = folder, pins = f.pins;
    final i = pins.indexOf(id);
    final archive = f.key == 'archive', muted = session.chatMuted(chat);
    Json latest() => session.chats[id] ?? chat;
    bool unread() =>
        (latest()['unread_count'] ?? 0) > 0 ||
        latest()['is_marked_as_unread'] == true;
    String t(String d, String e) => tr(context, d, e);
    final group = [
      'chatTypeBasicGroup',
      'chatTypeSupergroup',
    ].contains(chat['type']?['@type']);
    final channel = chat['type']?['is_channel'] == true;
    final currentPrefs = prefs;
    Json? role = group ? session.membership(chat) : null;
    if (group && role == null) {
      try {
        role = await getOwnRole(
          session,
          id,
        ).timeout(const Duration(seconds: 4));
      } catch (_) {}
    }
    if (!mounted || !identical(currentPrefs, prefs)) return;
    final action = await popover(
      context,
      [
        (
          'pin',
          Icons.push_pin_outlined,
          '${i < 0 ? t("Anheften", "Pin") : t("Anheftung lösen", "Unpin")} · ${pins.length}/20',
        ),
        if (i > 0) ('up', Icons.arrow_upward, t('Nach oben', 'Move up')),
        if (i >= 0 && i < pins.length - 1)
          ('down', Icons.arrow_downward, t('Nach unten', 'Move down')),
        (
          'archive',
          Icons.archive_outlined,
          archive
              ? t('Aus Archiv holen', 'Unarchive')
              : t('Archivieren', 'Archive'),
        ),
        if (unread())
          (
            'read',
            Icons.mark_chat_read_outlined,
            t('Als gelesen markieren', 'Mark as read'),
          ),
        (
          'folders',
          Icons.folder_open,
          t('Zum Ordner hinzufügen', 'Add to folder'),
        ),
        (
          'mute',
          muted ? Icons.volume_up : Icons.volume_off,
          muted ? t('Ton aktivieren', 'Unmute') : t('Stummschalten', 'Mute'),
        ),
        if (group && canLeave(role))
          (
            'leave',
            Icons.exit_to_app,
            channel
                ? t('Kanal verlassen', 'Leave channel')
                : t('Gruppe verlassen', 'Leave group'),
          ),
        if (canDestroy(latest(), role))
          (
            'destroy',
            Icons.delete_forever,
            channel
                ? t('Kanal für alle löschen', 'Delete channel for everyone')
                : t('Gruppe für alle löschen', 'Delete group for everyone'),
          ),
        if (canRemoveChat(chat, false, session.me?['id']) ||
            canRemoveChat(chat, true, session.me?['id']))
          (
            'deleteChat',
            Icons.delete_outline,
            t('Chat löschen', 'Delete chat'),
          ),
      ],
      at: rowPoint,
      changes: session,
    );
    if (!mounted || !identical(currentPrefs, prefs)) return;
    switch (action) {
      case 'leave':
      case 'destroy':
        if (await confirmExit(context, channel, action == 'destroy') &&
            mounted &&
            identical(currentPrefs, prefs)) {
          await session.guard(
            () => executeExit(session, chat, destroy: action == 'destroy'),
          );
        }
      case 'deleteChat':
        final revoke = await chooseRemoval(context, chat, session.me?['id']);
        if (revoke == null || !mounted || !identical(currentPrefs, prefs)) {
          return;
        }
        await session.guard(() async {
          final fresh = await session.api.call('getChat', {'chat_id': id});
          if (!mounted ||
              !identical(currentPrefs, prefs) ||
              fresh['id'] != id ||
              !canRemoveChat(fresh, revoke, session.me?['id'])) {
            throw StateError('Telegram · permission');
          }
          final result = await session.api.call('deleteChatHistory', {
            'chat_id': id,
            'remove_from_chat_list': true,
            'revoke': revoke,
          });
          if (result['@type'] != 'ok') {
            throw StateError('Telegram · Aktion abgelehnt');
          }
          if (mounted && identical(currentPrefs, prefs)) {
            session.removeConfirmedChat(id);
          }
        });
      case 'pin':
        if (session.chatFolders.sorting(f) || pins.indexOf(id) != i) return;
        if (i >= 0) {
          await session.guard(() => session.chatFolders.unpin(f, id));
          return;
        }
        if (f.togglePin(id)) {
          prefs.changed();
          if (i < 0) {
            await currentPrefs.pending;
            if (mounted &&
                identical(currentPrefs, prefs) &&
                !currentPrefs.failed &&
                f.pins.contains(id)) {
              pinTimeout?.cancel();
              setState(() => pinMark = (f,id));
              pinTimeout = Timer(const Duration(seconds: 8), finishPin);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    t(
                      'Chat angeheftet. Halte einen angehefteten Chat länger gedrückt und verschiebe ihn mit dem Finger an die gewünschte Position.',
                      'Chat pinned. Press and hold a pinned chat and drag it to the desired position.',
                    ),
                  ),
                ),
              );
            }
          }
        } else {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('20 / 20')));
        }
      case 'up':
      case 'down':
        if (session.chatFolders.sorting(f) || pins.indexOf(id) != i) return;
        await session.guard(() async {
          await session.chatFolders.reorderPins(
            f,
            List.of(pins),
            i,
            i + (action == 'up' ? -1 : 1),
          );
        });
      case 'archive':
        session.guard(() async {
          await session.api.call('addChatToList', {
            'chat_id': id,
            'chat_list': {
              '@type': archive ? 'chatListMain' : 'chatListArchive',
            },
          });
        });
      case 'read':
        if (unread()) session.guard(() => session.mark(latest(), true));
      case 'mute':
        session.guard(() async {
          final fresh = await session.api.call('getChat', {'chat_id': id});
          final settings = fresh['notification_settings'];
          if (settings is! Json) throw StateError('Telegram · settings');
          await session.api.call('setChatNotificationSettings', {
            'chat_id': id,
            'notification_settings': {
              ...settings,
              'use_default_mute_for': false,
              'mute_for': muted ? 0 : 2147483647,
            },
          });
        });
      case 'folders':
        await showFolderPicker(context, session, chat);
        if (mounted) setState(() {});
    }
  }

  Timer? pinTimeout;
  (Folder,int)? pinMark;
  void finishPin() {
    pinTimeout?.cancel();
    if (mounted && pinMark != null) setState(() => pinMark = null);
  }

  Offset? rowPoint;
  Future<void> folderMenu(String key, List<Json> chats, Offset? at) async {
    final f = prefs.folders
        .where(
          (v) =>
              v.key == key &&
              (v.telegramId != null || v.key.startsWith('custom-')),
        )
        .firstOrNull;
    final result = await popover(context, [
      if (f != null) ...[
        (
          'rename',
          Icons.edit,
          tr(context, 'Ordner umbenennen', 'Rename folder'),
        ),
        ('add', Icons.add, tr(context, 'Chats hinzufügen', 'Add chats')),
        (
          'remove',
          Icons.remove,
          tr(context, 'Chats entfernen', 'Remove chats'),
        ),
        (
          'delete',
          Icons.delete_outline,
          tr(context, 'Ordner löschen', 'Delete folder'),
        ),
      ],
      if (key == 'mancWorld' || prefs.strip.contains(key))
        (
          'move',
          Icons.swap_horiz,
          tr(context, 'Ordner verschieben', 'Move folder'),
        ),
      if (key != 'all' && key != 'mancWorld')
        (
          'hide',
          Icons.visibility_off_outlined,
          tr(context, 'Ausblenden', 'Hide'),
        ),
      if (key != 'new')
        (
          'read',
          Icons.done_all,
          tr(context, 'Alle als gelesen markieren', 'Mark all as read'),
        ),
    ], at: at);
    if (!mounted) return;
    if (f != null && prefs.folders.contains(f)) {
      if (result == 'rename') {
        await session.guard(() => editFolder(f));
        return;
      }
      if (result == 'add' || result == 'remove') {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                FolderChatPicker(session, f, remove: result == 'remove'),
          ),
        );
        if (mounted) setState(() {});
        return;
      }
      if (result == 'delete') {
        if (!await confirm(
              context,
              tr(
                context,
                'Nur den Ordner löschen? Alle Chats bleiben erhalten.',
                'Delete folder only? All chats will be kept.',
              ),
            ) ||
            !mounted ||
            !prefs.folders.contains(f)) {
          return;
        }
        await session.guard(() async {
          if (f.telegramId != null) {
            final r = await session.api.call('deleteChatFolder', {
              'chat_folder_id': f.telegramId,
              'leave_chat_ids': <int>[],
            });
            if (r['@type'] != 'ok') throw StateError('Telegram');
          }
          if (!mounted || !prefs.folders.contains(f)) return;
          if (selected == f) selected = null;
          prefs.folders.remove(f);
          prefs.changed();
        });
        return;
      }
    }
    if (result == 'hide') {
      hideFolder(key, true);
      return;
    }
    if (result == 'move') {
      setState(() {
        moving = key;
        draftOrder = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || moving != key) return;
        final tab = movingTab.currentContext;
        if (tab != null) Scrollable.ensureVisible(tab, alignment: .5);
      });
      return;
    }
    if (result != 'read') return;
    if (key == 'all' || key == 'mancWorld') {
      await markWorldRead(prefs);
      if (identical(session.preferences, prefs)) {
        unawaited(syncWorldReads(session));
      }
      if (key == 'mancWorld' || !mounted) return;
    }
    if (key == 'all' || key == 'private' || key == 'bots') {
      chats = chatCandidates(session).values.where((chat) {
        if (key == 'all') return true;
        final t = chat['type'];
        final bot =
            session.users[t?['user_id']]?['type']?['@type'] == 'userTypeBot';
        if (key == 'bots') return bot;
        return !bot &&
            ['chatTypePrivate', 'chatTypeSecret'].contains(t?['@type']);
      }).toList();
    }

    if ({'boxing', 'football', 'crime'}.contains(key)) {
      final name = key == 'boxing' ? 'box' : key;
      prefs.set(
        '${name}Read',
        List<String>.from(prefs.options['${name}Seen'] ?? []),
      );
      return;
    }
    await session.guard(() async {
      int failures = 0;
      for (final chat in chats) {
        if ((chat['unread_count'] ?? 0) > 0 ||
            chat['is_marked_as_unread'] == true) {
          try {
            await session.mark(chat, true);
          } catch (_) {
            failures++;
          }
        }
      }
      if (failures > 0) throw StateError('Telegram · $failures');
    });
  }

  void hideFolder(String key, bool hide) {
    final hidden = prefs.hiddenTabs;
    if (hide) {
      hidden.add(key);
    } else {
      hidden.remove(key);
    }
    setState(() {
      if (centre == key) centre = null;
      if (selected?.key == key) selected = null;
      moving = null;
      prefs.set('hiddenTabs', hidden.toList());
    });
  }

  void visibilityMenu() => glassSheet(
    context: context,
    builder: (d) => ListenableBuilder(
      listenable: prefs,
      builder: (c, _) => ListView(
        shrinkWrap: true,
        children: [
          ListTile(title: Text(tr(c, 'Sichtbare Ordner', 'Visible folders'))),
          for (final key in prefs.strip)
            if (key != 'all' && key != 'saved' && !originalTopics.contains(key))
              Glass(
                SwitchListTile(
                  value: !prefs.hiddenTabs.contains(key),
                  title: Text(switch (key) {
                    'boxing' => 'Boxing',
                    'football' => 'Football',
                    'crime' => 'True Crime',
                    'archive' => tr(c, 'Archiv', 'Archive'),
                    'new' => tr(c, 'Neu', 'New'),
                    'saved' => 'mancSpace',
                    'private' => tr(c, 'Privat', 'Private'),
                    _ => prefs.folders.firstWhere((f) => f.key == key).title,
                  }),
                  onChanged: (on) => hideFolder(key, !on),
                ),
              ),
        ],
      ),
    ),
  );
  Widget settings(BuildContext c) {
    const rules = {
      'ShowPhoneNumber': 'Telefonnummer',
      'AllowFindingByPhoneNumber': 'Auffindbarkeit über Telefonnummer',
      'ShowStatus': 'Online-Status',
      'ShowProfilePhoto': 'Profilbilder',
      'ShowLinkInForwardedMessages': 'Profilverlinkung',
      'AllowChatInvites': 'Gruppeneinladungen',
      'AllowCalls': 'Anrufberechtigungen',
      voicePermission: 'Sprach- & Videonachrichten',
      'Gifts': 'Geschenke',
    };
    String english(String name) => switch (name) {
      'ShowPhoneNumber' => 'Phone number',
      'AllowFindingByPhoneNumber' => 'Find me by phone number',
      'ShowStatus' => 'Online status',
      'ShowProfilePhoto' => 'Profile photos',
      'ShowLinkInForwardedMessages' => 'Profile link',
      'AllowChatInvites' => 'Group invitations',
      'AllowCalls' => 'Call permissions',
      voicePermission => 'Voice & video messages',
      'Gifts' => 'Gifts',
      _ => name,
    };
    void openRule(MapEntry<String, String> rule) => Navigator.push(
      c,
      MaterialPageRoute(
        builder: (_) => rule.key == voicePermission || rule.key == 'Gifts'
            ? GiftPermissions(session, voice: rule.key == voicePermission)
            : Privacy(session, 'userPrivacySetting${rule.key}', rule.value),
      ),
    );
    final entries = <(String, String, IconData, VoidCallback)>[
      ('Designs', 'Designs', Icons.auto_awesome, openDesigns),
      (
        'Benachrichtigungen & Töne',
        'Notifications & Sounds',
        Icons.notifications_active_outlined,
        () => Navigator.push(
          c,
          MaterialPageRoute(builder: (_) => AlertSettings(session)),
        ),
      ),
      (
        'Blockierte Nutzer',
        'Blocked Users',
        Icons.block,
        () => Navigator.push(
          c,
          MaterialPageRoute(
            builder: (_) => SecurityList(session, devices: false),
          ),
        ),
      ),
      (
        'Mein Profil',
        'My Profile',
        Icons.person,
        () => Navigator.push(
          c,
          MaterialPageRoute(
            builder: (_) => Profile(session, session.me!['id']),
          ),
        ),
      ),
      (
        'Sprache',
        'Language',
        Icons.translate,
        () => glassSheet(
          context: c,
          builder: (ctx) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final entry in {'system': 'System', ...languages}.entries)
                  Glass(
                    sheetOption(
                      ListTile(
                        leading: Icon(Icons.tune),
                        title: Text(entry.value),
                        trailing:
                            (prefs.options['lang'] ?? 'system') == entry.key
                            ? const Icon(Icons.check)
                            : null,
                        onTap: () {
                          Navigator.pop(ctx);
                          prefs.set(
                            'lang',
                            entry.key == 'system' ? null : entry.key,
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      if (settingsQuery.trim().isNotEmpty)
        (
          'Sichtbare Ordner',
          'Visible folders',
          Icons.folder_open,
          visibilityMenu,
        ),
      ('Datum & Zeitzone','Date & time zone',Icons.schedule,()=>route<void>(c, DateSettings(session.preferences))),
      ('Konten', 'Accounts', Icons.manage_accounts, () => accountMenu(c, settings: true)),
      if (session.initialized)
        ('Telefonnummer', 'Phone number', Icons.phone_outlined,
          () => route<void>(c, OwnPhone(accounts))),
      (
        'mancHub',
        'mancHub',
        Icons.hub,
        () => route<void>(
          c,
          HubSettings(session, () => setState(() => page = 4)),
        ),
      ),
      if (settingsQuery.trim().isNotEmpty)
        (
          'Alles als gelesen markieren',
          'Mark all as read',
          Icons.done_all,
          () async {
            if (await confirm(
              c,
              tr(
                c,
                'Alle Chats dieses Kontos einschließlich Archiv als gelesen markieren?',
                'Mark all chats on this account, including archived chats, as read?',
              ),
            )) {
              await session.guard(() async {
                for (final list in ['chatListMain', 'chatListArchive']) {
                  await session.api.call('readChatList', {
                    'chat_list': {'@type': list},
                  });
                }
              });
            }
          },
        ),
      (
        'Aktive Sitzungen',
        'Active Sessions',
        Icons.devices,
        () => Navigator.push(
          c,
          MaterialPageRoute(
            builder: (_) => SecurityList(session, devices: true),
          ),
        ),
      ),
      (
        'Schnellreaktion',
        'Quick reaction',
        Icons.add_reaction,
        () => Navigator.push(
          c,
          MaterialPageRoute(builder: (_) => QuickSettings(prefs)),
        ),
      ),
      if (settingsQuery.trim().isNotEmpty) ...[
        ...designLinks(c, session),
        ...effectLinks(c, session),
      ],
      (
        'App-Sperre',
        'App lock · PIN · Face ID',
        Icons.shield,
        () => route<void>(c, ProtectionSettings(session)),
      ),
      (
        'Zwei-Stufen-Verifizierung',
        'Two-step verification',
        Icons.verified_user,
        () => twoStep(c, session),
      ),
      ('Passkeys','Passkeys',Icons.key,()=>route<void>(c,TelegramSecurity(session,keys:true))),
      ('Automatische Nachrichtenlöschung','Auto-delete messages',Icons.timer,()=>route<void>(c,TelegramSecurity(session,keys:false))),
      (
        'App-Berechtigungen',
        'App permissions',
        Icons.phonelink_lock,
        () => route<void>(c, const PermissionsPage()),
      ),
      (
        'Daten & Speicher',
        'Data and storage',
        Icons.storage,
        () => route<void>(c, DataSettings(session)),
      ),
      ('Energiesparmodus','Power saving',Icons.battery_saver,()=>route<void>(c,PowerSettings(session.preferences))),
      for (final bio in [true, false])
        (
          bio ? 'Bio' : 'Geburtstag',
          bio ? 'Bio' : 'Birthday',
          bio ? Icons.info_outline : Icons.cake_outlined,
          () => session.guard(() => profileRules(c, session, bio)),
        ),
      if (settingsQuery.trim().isNotEmpty)
        for (final rule in rules.entries)
          (
            rule.value,
            english(rule.key),
            Icons.privacy_tip_outlined,
            () => openRule(rule),
          ),
    ];
    Widget setting((String,String,IconData,VoidCallback) e) {
      final leading=AppStyle.of(c).emblem(e.$3.codePoint) ?? Icon(e.$3,color: AppStyle.of(c).ink ?? Theme.of(c).colorScheme.primary);
      final title=Text(tr(c,e.$1,e.$2),style:e.$1=='Designs'?const TextStyle(fontWeight:FontWeight.bold):null);
      final Widget? content=switch(e.$1) {
        'Benachrichtigungen & Töne'=>AlertSettings(session),
        'Blockierte Nutzer'=>SecurityList(session,devices:false),
        'Aktive Sitzungen'=>SecurityList(session,devices:true),
        'Sprache'=>Column(children:[
          for(final entry in {'system':'System',...languages}.entries)
            ListTile(title:Text(entry.value),trailing:(prefs.options['lang']??'system')==entry.key?const Icon(Icons.check):null,
              onTap:()=>prefs.set('lang',entry.key=='system'?null:entry.key)),
        ]),
        'Konten'=>accountChoices(c,null),
        'Datum & Zeitzone'=>DateSettings(prefs),
        'Telefonnummer' when e.$3==Icons.phone_outlined=>OwnPhone(accounts),
        'mancHub'=>HubSettings(session,()=>setState(()=>page=4)),
        'Schnellreaktion'=>QuickSettings(prefs),
        'App-Sperre'=>ProtectionSettings(session),
        'Passkeys'=>TelegramSecurity(session,keys:true),
        'Automatische Nachrichtenlöschung'=>TelegramSecurity(session,keys:false),
        'App-Berechtigungen'=>const PermissionsPage(),
        'Daten & Speicher'=>DataSettings(session),
        'Energiesparmodus'=>PowerSettings(prefs),
        'Bio'||'Geburtstag' when settingsQuery.trim().isEmpty=>Column(children:[
          for(final restricted in [false,true]) ListTile(
            title:Text(!restricted?tr(c,'Jeder','Everyone'):e.$1=='Bio'?tr(c,'Gruppen ausschließen','Exclude groups'):tr(c,'Ausgewählte Personen','Selected people')),
            onTap:()=>session.guard(()=>profileRules(c,session,e.$1=='Bio',restricted:restricted))),
        ]),
        _=>null,
      };
      if(content==null) return ListTile(leading:leading,title:title,onTap:e.$4);
      return SettingBranch(key:ValueKey(e.$1),leading:leading,title:title,content:content,
        editor:const {'Blockierte Nutzer','Aktive Sitzungen','Schnellreaktion','mancHub'}.contains(e.$1));
    }
    Widget wrapSetting(Widget item,{required int variant,required double radius, required double blur}) =>
      item is SettingBranch ? item : MenuPanel(item,variant:variant,radius:radius,blur:blur);
    const sections = [
      'Personalisierung',
      'Konto & Profil',
      'Privatsphäre & Sicherheit',
      'Chats & Benachrichtigungen',
    ];
    int section(String name) => switch (name) {
      'Konten' || 'Gespeichertes' || 'Mein Profil' => 1,
      'Blockierte Nutzer' ||
      'Aktive Sitzungen' ||
      'Telefonnummer' ||
      'Auffindbarkeit über Telefonnummer' ||
      'Bio' || 'Geburtstag' ||
      'Online-Status' ||
      'Profilbilder' ||
      'Profilverlinkung' ||
      'Gruppeneinladungen' ||
      'App-Sperre' ||
      'App-Berechtigungen' ||
      'Passkeys' || 'Automatische Nachrichtenlöschung' || 'Zwei-Stufen-Verifizierung' ||
      'Sprach- & Videonachrichten' || 'Geschenke' || 'Anrufberechtigungen' => 2,
      'Benachrichtigungen & Töne' ||
      'Schnellreaktion' ||
      'Alles als gelesen markieren' ||
      'Energiesparmodus' || 'Daten & Speicher' ||
      'Sichtbare Ordner' => 3,
      _ => 0,
    };
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: TextField(
            key: const ValueKey('settings-search'),
            showCursor: false,
            decoration: InputDecoration(
              hintText: tr(c, 'Einstellungen suchen', 'Search settings'),
              prefixIcon: const Icon(Icons.search),
              border: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(28)),
              ),
            ),
            onChanged: (v) => setState(() => settingsQuery = v.toLowerCase()),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12,0,12,16),
            child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children: [
              for (var i = 0; i < sections.length; i++) ...[
                if (settingsQuery.trim().isEmpty && i != 4)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 12, 8, 7),
                    child: Text(
                      sections[i],
                      style: Theme.of(c).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontSize:
                            (Theme.of(c).textTheme.bodyLarge?.fontSize ?? 16) *
                            1.2,
                      ),
                    ),
                  ),
                for (final e in entries.where((e) => (e.$2 == 'Phone number' && e.$3 == Icons.phone_outlined ? 1 : section(e.$1)) == i))
                  if ('${e.$1} ${e.$2} ${designTerms(e)}'
                      .toLowerCase()
                      .contains(settingsQuery.trim()))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: wrapSetting(
                        setting(e),
                        variant: e.$3.codePoint,
                        radius: 17,
                        blur: 4,
                      ),
                    ),
                if (i == 2 && settingsQuery.trim().isEmpty)
                  SettingBranch(
                      key: const PageStorageKey('telegram-permissions'),
                      leading: AppStyle.of(c).emblem(2) ?? Icon(
                        Icons.privacy_tip_outlined,
                        color: AppStyle.of(c).ink ?? Theme.of(c).colorScheme.primary,
                      ),
                      title: Text(tr(c, 'Berechtigungen', 'Permissions')),
                      content:Column(children: [
                        for (final rule in rules.entries)
                          SettingBranch(
                            key:ValueKey('privacy-${rule.key}'),
                            title: Text(tr(c, rule.value, english(rule.key))),
                            editor:false,
                            content: rule.key==voicePermission||rule.key=='Gifts'
                              ? GiftPermissions(session,voice:rule.key==voicePermission)
                              : Privacy(session,'userPrivacySetting${rule.key}',rule.value),
                          ),
                      ]),
                  ),
                if (i == 0 && 'update'.contains(settingsQuery.trim()))
                  const UpdateTile(),
              ],
              if (settingsQuery.trim().isEmpty ||
                  'app-version app version app-entwicklung mancagram'.contains(
                    settingsQuery.trim(),
                  ))
                const AppInformation(),
            ]),
          ),
        ),
      ],
    );
  }

  Future<List<Json>>? contacts;
  Future<List<Json>> fetchContacts() async {
    final ids = await session.api.call('getContacts');
    final results = <Json>[];
    for (final id in ids['user_ids']) {
      results.add(await session.api.call('getUser', {'user_id': id}));
    }
    return results..sort((a, b) => name(a).compareTo(name(b)));
  }

  Future<void> globalSearch() async {
    final result = await Navigator.push<Json>(
      context,
      MaterialPageRoute(builder: (_) => GlobalLookup(session, initial: query)),
    );
    if (result == null || !mounted) return;
    if (result['@type'] == 'chat') {
      open(result);
    } else {
      final chat =
          session.chats[result['chat_id']] ??
          await session.api.call('getChat', {'chat_id': result['chat_id']});
      if (mounted) {
        await Navigator.push(
          context,
          roomRoute(session, chat, highlight: result['id']),
        );
      }
    }
  }

  Widget list(BuildContext c) {
    final main = session.visible(false, '');
    final archived = session.visible(true, '');
    final lists = {
      for (final f in prefs.folders)
        f: session.chatFolders.entries(f, main: main, archive: archived),
    };
    final chats = lists[folder]!
        .where(
          (m) =>
              m['title'].toString().toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    final visible = prefs.visibleStrip
        .where(
          (k) =>
              !originalTopics.contains(k) && k != 'saved' && k != 'mancWorld',
        )
        .toList();
    final order = <String>{
      if (moving != null && draftOrder != null)
        ...draftOrder!.where(visible.contains),
      ...visible,
    }.toList();
    void confirmOrder() {
      if (draggingFolder) return;
      if (draftOrder != null && order.contains(moving)) {
        final key = moving!;
        final index = order.indexOf(key);
        if (index != visible.indexOf(key)) {
          final tabs = [...prefs.strip]..remove(key);
          final next = index == 0
              ? 0
              : index + 1 == order.length
              ? tabs.length
              : tabs.indexOf(order[index + 1]);
          tabs.insert(next, key);
          prefs.saveStrip(tabs);
        }
      }
      setState(() {
        draftOrder = null;
        moving = null;
      });
    }

    final skin = prefs.skin;
    final styleBackground = AppStyle.paper(prefs, false) != null;
    final artwork =
        !styleBackground && !prefs.classic &&
        skin.art != null &&
        prefs.options['specialHeader'] != false;
    final waves = !styleBackground && StandardBanner.applies(prefs);
    final hideWordmark = prefs.options['standardWordmark'] == false &&
        (prefs.classic || standardSkins.any((v) => v.key == prefs.rawSkin.key));
    final image = prefs.classic || styleBackground ? null : prefs.image(prefs.banner);
    final bg = prefs.color('list') ?? Theme.of(c).colorScheme.surface;
    final fg = AppStyle.of(c).cardInk(prefs,Theme.of(c)) ?? (prefs.classic
        ? Theme.of(c).colorScheme.onSurface
        : readable(prefs.color('cardColor') ?? bg, prefs.color('font')));
    Widget folderSurface(BuildContext ctx,Widget chip,bool chosen){
                if(prefs.classic || AppStyle.of(ctx)==AppStyle.luxury)return chip;
                return MenuPanel(Builder(builder:(inner){
                  final ink=DefaultTextStyle.of(inner).style.color??Theme.of(ctx).colorScheme.onSurface;
                  final theme=ChipTheme.of(inner);
                  return Theme(data:Theme.of(inner).copyWith(canvasColor:Colors.transparent),child:ChipTheme(data:theme.copyWith(
                    backgroundColor:Colors.transparent,
                    shape:const StadiumBorder(),
                    color:const WidgetStatePropertyAll(Colors.transparent),
                    selectedColor:Colors.transparent,
                    side:BorderSide.none,
                    elevation:0,
                    pressElevation:0,
                    labelStyle:theme.labelStyle?.copyWith(color:ink,fontWeight:chosen ? FontWeight.bold : null,decoration:chosen ? TextDecoration.underline : null),
                    secondaryLabelStyle:theme.labelStyle?.copyWith(color:ink,fontWeight:FontWeight.bold),
                  ),child:chip));
                }),radius:22);
    }
    Widget chip(Folder f) {
      final count = lists[f]!.fold<int>(
        0,
        (n, m) => n + (m['unread_count'] as int? ?? 0),
      );
      final title = switch (f.key) {
        'all' => tr(c, 'Alle', 'All'),
        'archive' => tr(c, 'Archiv', 'Archived'),
        'private' => tr(c, 'Privat', 'Private'),
        _ =>
          prefs.folders.any(
                (other) =>
                    other != f &&
                    ({
                              'privat',
                              'private',
                            }.contains(f.title.trim().toLowerCase()) &&
                            other.key == 'private' ||
                        other.title.trim().toLowerCase() ==
                            f.title.trim().toLowerCase()),
              )
              ? '${f.title} · ${f.telegramId == null ? "lokal" : "Telegram"}'
              : f.title,
      };
      return GestureDetector(
        child: Padding(
          padding: EdgeInsets.zero,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Builder(builder:(ctx){
                final chip=ChoiceChip(
                chipAnimationStyle: folderChipMotion,
                label: folderLabel(title, count: count),
                selected: !boxing && f == folder,
                showCheckmark: false,
                onSelected: (_) {
                  setState(() {
                    boxing = false;
                    addAt=selected==f && addAt==f.key ? null : f.key;
                    selected = f;
                  });
                },
              );
                return folderSurface(ctx,chip,!boxing && f==folder);
              }),
              if (!boxing &&
                  f == folder &&
                  moving==null && addAt==f.key)
                Glass(
                  IconButton(
                    key: const ValueKey('folder-add-chats'),
                    tooltip:switch(f.key){
                      'all'=>tr(c,'Aus Archiv holen','Unarchive'),
                      'archive'=>tr(c,'Archivieren','Archive'),
                      _=>tr(c,'Chats hinzufügen','Add chats'),
                    },
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 32,
                    ),
                    icon: const Icon(Icons.add),
                    onPressed: () async {
                      await Navigator.push(
                        c,
                        MaterialPageRoute<void>(
                          builder: (_) => FolderChatPicker(session, f),
                        ),
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                  metal: true,
                ),
            ],
          ),
        ),
      );
    }

    return Stack(
      key: ValueKey(homeRevision),
      fit: StackFit.expand,
      children: [
        if (!boxing) SceneBackground(prefs),
        Column(
          children: [
            if (!boxing) ...[
              Stack(
                children: [
                  if (artwork)
                    SizedBox(
                      width: double.infinity,
                      height: skin.cover20
                          ? math.min(
                              MediaQuery.sizeOf(c).height *
                                  (skin.openField == null ? .29 : .34),
                              math.max(
                                MediaQuery.sizeOf(c).height * .2,
                                MediaQuery.sizeOf(c).width * skin.headerRatio,
                              ),
                            )
                          : skin.luxuryArt
                          ? math.min(
                              MediaQuery.sizeOf(c).height * .29,
                              MediaQuery.sizeOf(c).width *
                                  (skin.art == 'f32' ? 0.37 : .43),
                            )
                          : math.min(
                              MediaQuery.sizeOf(c).height * .21,
                              MediaQuery.sizeOf(c).width *
                                  switch (skin.art) {
                                    final String id when id.startsWith('f') =>
                                      .486,
                                    '01' => .44,
                                    '10' => .46,
                                    '02' || '03' => .325,
                                    _ => .36,
                                  },
                            ),
                      child:
                          skin.full ||
                              (skin.art?.startsWith('f') ?? false) ||
                              paper(prefs, 'listArt') != null
                          ? null
                          : ColoredBox(
                              color: Color(skin.background),
                              child: SceneArt(skin, prefs, top: true),
                            ),
                    )
                  else if (hideWordmark && (waves || image != null))
                    const AspectRatio(aspectRatio: 1280 / 426)
                  else if (waves)
                    StandardBanner(prefs)
                  else if (image != null)
                    AspectRatio(
                      aspectRatio: 1280 / 426,
                      child: Image(image: image, fit: BoxFit.contain),
                    ),
                  if (!artwork && !waves &&
                      (image == null ||
                          ![
                            'Metallic Blue',
                            'Galaxy',
                          ].contains(banners[prefs.banner])))
                    Visibility.maintain(
                      visible: !hideWordmark,
                      child: Padding(
                      padding: const EdgeInsets.only(right: 150),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: FittedBox(fit: BoxFit.scaleDown,child: Text(
                          'mancAgram',
                          style: Theme.of(c).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: image == null
                                ? Theme.of(c).colorScheme.primary
                                : Colors.white,
                          ),
                        )),
                      ),
                    )),
                  Positioned(
                    top: 1,
                    right: artwork ? 4 : 53,
                    child: Glass(
                      IconButton(
                        key: const ValueKey('new-chat'),
                        icon: const MetalIcon(Icons.edit_square, size: 20),
                        tooltip: tr(c, 'Neuer Chat', 'New chat'),
                        onPressed: () async {
                          final selected = await createMenu(context, session);
                          if (mounted && selected != null) open(selected);
                        },
                      ),
                      radius: 24,
                    ),
                  ),
                  Positioned.fill(
                    child: LayoutBuilder(
                      builder: (c, b) {
                        final tall = artwork && b.maxHeight >= 146;
                        return Align(
                          alignment: artwork
                              ? Alignment.centerRight
                              : Alignment.topRight,
                          child: Padding(
                            padding: EdgeInsets.only(
                              top: artwork ? 0 : 1,
                              right: tall
                                  ? 4
                                  : artwork
                                  ? 54
                                  : 102,
                            ),
                            child: StoryButton(session),
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: artwork ? null : 1,
                    bottom: artwork ? 1 : null,
                    right: 4,
                    child: Glass(
                      IconButton(
                        key: const ValueKey('cover-designs'),
                        tooltip: 'Designs',
                        onPressed: openDesigns,
                        icon: const Icon(Icons.edit_outlined, size: 18),
                      ),
                      radius: 28,
                      blur: 4,
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Glass(
                  SearchBar(
                    shape: const WidgetStatePropertyAll(StadiumBorder()),
                    side: const WidgetStatePropertyAll(BorderSide.none),
                    backgroundColor: const WidgetStatePropertyAll(
                      Colors.transparent,
                    ),
                    leading: const Icon(Icons.search),
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    hintText: tr(c, 'Globale Suche', 'Global search'),
                    onTap: globalSearch,
                    readOnly: true,
                    onSubmitted: (_) => globalSearch(),
                    trailing: [
                      IconButton(
                        icon: const Icon(Icons.contacts_outlined),
                        tooltip: 'Kontakte',
                        onPressed: () => setState(() {
                          contacts = fetchContacts();
                          page = 0;
                        }),
                      ),
                      IconButton(
                        icon: const Icon(Icons.travel_explore),
                        onPressed: globalSearch,
                      ),
                    ],
                    onChanged: (v) => setState(() => query = v),
                  ),
                ),
              ),
            ],
            SizedBox(
              height: 52,
              child: Row(
                children: [
                  Expanded(
                    child: ReorderableListView(
                      scrollDirection: Axis.horizontal,
                      buildDefaultDragHandles: false,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      autoScrollerVelocityScalar: 28,
                      onReorderStart: (_) =>
                          setState(() => draggingFolder = true),
                      onReorderEnd: (slot) {
                        // Flutter finishes a changed drop in onReorderItem after animating.
                        final from = order.indexOf(moving ?? '');
                        if (slot == from || slot == from + 1) {
                          setState(() => draggingFolder = false);
                        }
                      },
                      onReorderItem: (a, b) {
                        if (moving == null || order[a] != moving) return;
                        final list = [...order];
                        list.insert(b, list.removeAt(a));
                        setState(() {
                          draftOrder = list;
                          draggingFolder = false;
                        });
                      },
                      proxyDecorator: (child, i, animation) => ScaleTransition(
                        scale: animation.drive(Tween(begin: 1.0, end: 1.08)),
                        child: Material(
                          type: MaterialType.transparency,
                          child: child,
                        ),
                      ),
                      children: [
                        for (final (i, key) in order.indexed)
                          GestureDetector(
                            key: ValueKey(key),
                            behavior: HitTestBehavior.opaque,
                            onLongPressStart: moving != null
                                ? null
                                : (details) {
                                    final entries = key == 'saved'
                                        ? main
                                              .where(
                                                (m) =>
                                                    m['id'] ==
                                                    session.me?['id'],
                                              )
                                              .toList()
                                        : lists.entries
                                                  .where(
                                                    (v) => v.key.key == key,
                                                  )
                                                  .firstOrNull
                                                  ?.value ??
                                              <Json>[];
                                    folderMenu(
                                      key,
                                      entries,
                                      details.globalPosition,
                                    );
                                  },
                            child: Builder(
                              builder: (_) {
                                final item = Center(
                                  key: moving == key ? movingTab : null,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: switch (key) {
                                      'new' => folderSurface(c,ActionChip(
                                        chipAnimationStyle: folderChipMotion,
                                        label: folderLabel(
                                          tr(c, 'Neu', 'New'),
                                        ),
                                        onPressed: () => editFolder(),
                                      ),false),
                                      _ => chip(
                                        prefs.folders.firstWhere(
                                          (f) => f.key == key,
                                        ),
                                      ),
                                    },
                                  ),
                                );
                                return moving == key
                                    ? ReorderableDragStartListener(
                                        index: i,
                                        child: AbsorbPointer(
                                          child: Glass(item),
                                        ),
                                      )
                                    : AbsorbPointer(
                                        absorbing: moving != null,
                                        child: item,
                                      );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (moving != null)
                    IconButton(
                      key: const ValueKey('confirm-folder-order'),
                      tooltip: tr(c, 'Reihenfolge bestätigen', 'Confirm order'),
                      icon: const Icon(Icons.check),
                      onPressed: draggingFolder ? null : confirmOrder,
                    ),
                ],
              ),
            ),
            Expanded(
              child: boxing
                  ? centre == 'boxing'
                        ? BoxFeed(session)
                        : NewsCentre(session, centre!, key: ValueKey(centre))
                  : Material(
                      color: Colors.transparent,
                      child: Listener(
                        onPointerDown: (e) => rowPoint = e.position,
                        child: PinnedCards(
                          session,
                          folder,
                          chats,
                          EdgeInsets.fromLTRB(
                            9,
                            3,
                            9,
                            artwork ? MediaQuery.sizeOf(c).width * .21 : 10,
                          ),
                          (context, chat, dragEnabled) {
                            final pinned = folder.pins.contains(chat['id']);
                            final card = Glass(
                                Material(
                                  type: MaterialType.transparency,
                                  child: ChatRow(
                                    session,
                                    chat,
                                    fg,
                                    pinned,
                                    () => open(chat),
                                    dragEnabled ? null : () => options(chat),
                                    openReaction: () => Navigator.push(
                                      context,
                                      roomRoute(session, chat, reaction: true),
                                    ),
                                    openMention: () => Navigator.push(
                                      context,
                                      roomRoute(session, chat, mention: true),
                                    ),
                                  ),
                                ),
                                radius: 19,
                                chatCard: prefs,
                                blur: 0,
                                color: bg,
                                opacity:
                                    skin.art == null &&
                                        paper(prefs, 'listArt') == null
                                    ? .95
                                    : .73,
                            );
                            return ChatDimensions(
                              prefs,
                              child: pinned && pinMark == (folder,chat['id'])
                                  ? PinPulse(card, prefs)
                                  : unreadDirectFrame(session, chat, card),
                            );
                          },
                          options,
                          positioning: (id) {
                            if (id != null && pinMark == (folder,id)) {
                              pinTimeout?.cancel();
                            } else {
                              finishPin();
                            }
                          },
                          key: PageStorageKey(
                            'overview-${session.slot}-${folder.key}',
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: session,
    builder: (c, _) {
      final ready = session.initialized;
      final nav = navigationOrder(prefs);
      if (ready && session.identified) {
        publisher.observe(ProfileShare(session), Theme.of(c).brightness);
      } else {
        publisher.clear();
      }
      if (ready && session.identified && !identical(prepared, prefs)) {
        prepared = prefs;
        final share = ProfileShare(session);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && share.valid && session.initialized) {
            prepareConnect(context, share);
          }
        });
      }
      return Scaffold(
        appBar: ready && page == 1
            ? null
            : AppBar(
                leading: ready && (page == 0 || page == 4)
                    ? BackButton(onPressed: returnHome)
                    : null,
                title: Text(
                  !ready
                      ? 'mancAgram'
                      : page == 4
                      ? "mancHub"
                      : page == 0
                      ? tr(c, 'Kontakte', 'Contacts')
                      : tr(c, 'Einstellungen', 'Settings'),
                ),
                actions: [
                  const HomeButton(),
                  Glass(
                    IconButton(
                      onPressed: () => accountMenu(c),
                      icon: const MetalIcon(Icons.switch_account),
                    ),
                  ),
                ],
              ),
        bottomNavigationBar: !ready
            ? null
            // Use the bar's insets after Scaffold has removed the top padding.
            : Builder(builder: (bar) => fixedControls(bar, SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 5),
                  child: Glass(
                    NavigationBar(
                      selectedIndex: nav.indexOf(page).clamp(0, nav.length - 1),
                      onDestinationSelected: (index) {
                        final i = nav[index];
                        if (i == 3) {
                          Navigator.push(
                            c,
                            MaterialPageRoute(
                              builder: (_) =>
                                  Profile(session, session.me!['id']),
                            ),
                          );
                          return;
                        }
                        setState(() {
                          addAt=null;
                          page = i;
                          query = '';
                          settingsQuery = '';
                        });
                      },
                      destinations: [
                        for (final i in nav)
                          switch (i) {
                            4 => const NavigationDestination(
                              icon: Icon(Icons.hub_outlined),
                              label: 'mancHub',
                            ),
                            1 => const NavigationDestination(
                              icon: Icon(Icons.forum_outlined),
                              label: 'Chats',
                            ),
                            2 => NavigationDestination(
                              icon: const UpdateIndicator(Icon(Icons.settings_outlined)),
                              label: tr(c, 'Einstellungen', 'Settings'),
                            ),
                            _ => NavigationDestination(
                              icon: Avatar(
                                session,
                                session.me,
                                size: 26,
                                key: ValueKey(session.me!['id']),
                              ),
                              label: tr(c, 'Mein Profil', 'My Profile'),
                            ),
                          },
                      ],
                    ),
                    radius: 30,
                  ),
                ),
              ))),
        body: SafeArea(
          child: Column(
            children: [
              if (session.error != null || prefs.failed)
                Text(
                  session.error ?? tr(c, 'Speicherfehler', 'Storage error'),
                  style: TextStyle(color: Theme.of(c).colorScheme.error),
                ),
              Expanded(
                child: !ready
                    ? Center(
                        child: session.ready
                            ? const CircularProgressIndicator()
                            : Login(session, key: ValueKey(session.state)),
                      )
                    : page == 4
                    ? Hub(session, saved)
                    : page == 2
                    ? settings(c)
                    : page == 1
                    ? list(c)
                    : FutureBuilder<List<Json>>(
                        future: contacts,
                        builder: (ctx, snap) {
                          if (snap.hasError) return Text(snap.error.toString());
                          if (!snap.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          return ListView.builder(
                            itemCount: snap.data!.length,
                            itemBuilder: (_, i) {
                              final cached = snap.data![i];
                              final u = session.users[cached['id']] ?? cached;
                              final label = presence(ctx, u);
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: Glass(
                                  ListTile(
                                    leading: Avatar(session, u),
                                    title: Text(name(u)),
                                    subtitle: label.isEmpty
                                        ? null
                                        : Text(
                                            label,
                                            style: TextStyle(
                                              color:
                                                  u['status']?['@type'] ==
                                                      'userStatusOnline'
                                                  ? Theme.of(ctx)
                                                        .colorScheme
                                                        .primary
                                                  : null,
                                            ),
                                          ),
                                    trailing: session.isBlocked(u['id'])
                                        ? const Icon(
                                            Icons.block,
                                            color: Colors.red,
                                          )
                                        : null,
                                    onTap: () => private(u['id']),
                                  ),
                                  radius: 20,
                                  blur: 4,
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

// Keep navigation outside content initialization, loading and metadata rebuilds.
// The route keeps the previous page mounted. Its interactive edge recognizer
// runs on both platforms, independently of the app's visual theme.
PageRoute<void> roomRoute(
  Session session,
  Json chat, {
  String? language,
  int? highlight,
  Json? linkedMessage,
  bool showTranslation = false,
  bool fromAlert = false,
  bool mention = false,
  bool reaction = false,
}) => CupertinoPageRoute<void>(
  builder: (_) => Room(
    session,
    chat,
    language: language,
    showTranslation: showTranslation,
    highlight: highlight,
    linkedMessage: linkedMessage,
    fromAlert: fromAlert,
    mention: mention,
    reaction: reaction,
  ),
);

class Room extends StatelessWidget {
  final Session session;
  final Json chat;
  final String? language;
  final int? highlight;
  final Json? linkedMessage;
  final bool showTranslation, fromAlert, mention, reaction;
  const Room(
    this.session,
    this.chat, {
    super.key,
    this.language,
    this.highlight,
    this.linkedMessage,
    this.showTranslation = false,
    this.fromAlert = false,
    this.mention = false,
    this.reaction = false,
  });
  @override
  Widget build(BuildContext context) => ChatGuard(
    session,
    chat,
    ListenableBuilder(
      listenable: session.preferences,
      builder: (context, _) => LiveLayers(
        session,
        chat['id'],
        GroupSurface(
          session,
          chat['id'],
          Scaffold(
            resizeToAvoidBottomInset: false,
            body: Stack(
              fit: StackFit.expand,
              children: [
                BackdropScene(
                  roomBackdrop(session, chat['id']),
                  assigned(session, chat['id']) ?? session.preferences.skin,
                  area: PaperArea.chat,
                ),
                _Conversation(
                  session,
                  chat,
                  language: language,
                  highlight: highlight,
                  linkedMessage: linkedMessage,
                  showTranslation: showTranslation,
                  fromAlert: fromAlert,
                  mention: mention,
                  reaction: reaction,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _ChatTitle extends StatelessWidget {
  final String title;
  final double nameSize;
  const _ChatTitle(this.title, this.nameSize);
  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style
        .copyWith(fontWeight: FontWeight.w700, fontSize: nameSize);
    final painter = TextPainter(
      text: TextSpan(text: title, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    final height = painter.height;
    painter.dispose();
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (_, box) {
          final size = width > box.maxWidth
              ? (nameSize * box.maxWidth / width).clamp(12.0, nameSize)
              : nameSize;
          return Align(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: 1,
            child: Text(
              title,
              style: style.copyWith(fontSize: size),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );
        },
      ),
    );
  }
}

class _Conversation extends StatefulWidget {
  final Session session;
  final Json chat;
  final String? language;
  final int? highlight;
  final Json? linkedMessage;
  final bool showTranslation, fromAlert, mention, reaction;
  const _Conversation(
    this.session,
    this.chat, {
    this.language,
    this.highlight,
    this.linkedMessage,
    required this.showTranslation,
    required this.fromAlert,
    required this.mention,
    required this.reaction,
  });
  @override
  State<_Conversation> createState() => _Room();
}

class _Room extends State<_Conversation> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  bool get isGroupRoom {
    final type = widget.chat['type'];
    return type?['@type'] == 'chatTypeBasicGroup' ||
        type?['@type'] == 'chatTypeSupergroup' && type?['is_channel'] != true;
  }

  bool get openAtLatest =>
      isGroupRoom ||
      const {'chatTypePrivate', 'chatTypeSecret', 'chatTypeSupergroup'}
          .contains(widget.chat['type']?['@type']);

  Set<int> noticeMembers(dynamic content, dynamic sender) {
    if (!isGroupRoom) return const {};
    if (content?['@type'] == 'messageChatDeleteMember') {
      final uid = content['user_id'];
      return uid is int && uid > 0 ? {uid} : const {};
    }
    if (content?['@type'] != 'messageChatAddMembers') return const {};
    final ids = content['member_user_ids'];
    if (ids is! List) return const {};
    return ids.whereType<int>().where((uid) =>
        uid > 0 && uid != sender?['user_id']).toSet();
  }

  Widget memberNotice(Json message) {
    final ids = noticeMembers(message['content'], message['sender_id']);
    return ListenableBuilder(
      key: message['is_outgoing'] == true || message['sending_state'] != null
          ? null
          : visibleRows.putIfAbsent(message['id'], () => GlobalKey()),
      listenable: widget.session,
      builder: (context, _) {
        final names = ids.map((uid) =>
            display(widget.session.sender(user(uid)))).toList();
        if (names.any((name) => name.isEmpty)) return const SizedBox.shrink();
        final who = names.join(', ');
        final String text;
        if (message['content']['@type'] == 'messageChatDeleteMember') {
          text = message['sender_id']?['user_id'] == ids.single
              ? tr(context, '$who hat die Gruppe verlassen.',
                  '$who left the group.')
              : tr(context, '$who wurde aus der Gruppe entfernt.',
                  '$who was removed from the group.');
        } else {
          text = names.length == 1
              ? tr(context, '$who wurde der Gruppe hinzugefügt.',
                  '$who was added to the group.')
              : tr(context, '$who wurden der Gruppe hinzugefügt.',
                  '$who were added to the group.');
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
            ),
          ),
        );
      },
    );
  }

  // Keep the original TDLib pages intact for cursor advancement and admin logs.
  bool hiddenMembership(dynamic content, dynamic sender) {
    if (!isGroupRoom) return false;
    if (noticeMembers(content, sender).isNotEmpty) return false;
    return const {
      'messageChatAddMembers',
      'messageChatJoinByLink',
      'messageChatJoinByRequest',
      'messageChatJoinFromCommunity',
      'messageChatDeleteMember',
    }.contains(content?['@type']);
  }

  bool get contentLocked =>
      (widget.session.chats[id]?['has_protected_content'] ??
          widget.chat['has_protected_content']) ==
      true;
  Widget transcriptText(String value) =>
      contentLocked ? Text(value) : SelectableText(value);

  final viewport = GlobalKey();
  final visibleRows = <int, GlobalKey>{};
  final reported = <int>{};
  bool queued = false, reporting = false, again = false;
  Timer? retryRead;
  int failures = 0;
  _KeyboardDismissState? _keyboardOverlay;
  Animation<double>? opening;
  void routeChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) checkViews();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    final overlay = context.findAncestorStateOfType<_KeyboardDismissState>();
    if (_keyboardOverlay != overlay) {
      _keyboardOverlay?.roomVisibility(this, false);
      _keyboardOverlay = overlay;
    }
    overlay?.roomVisibility(this, route?.isCurrent == true);
    final animation = route?.animation;
    if (animation != opening) {
      opening?.removeStatusListener(routeChanged);
      opening = animation;
      opening?.addStatusListener(routeChanged);
    }
    checkViews();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(refreshHearts());
      checkViews();
    }
  }

  void checkViews() {
    if (queued || !mounted) return;
    queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      queued = false;
      if (mounted) {
        startVisiblePulse();
        reportVisible();
      }
    });
  }

  Future<void> reportVisible() async {
    if (unreadBoundary != null ||
        !opened ||
        resolvingMention ||
        locating ||
        initialJump ||
        !widget.session.ready ||
        (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) !=
            AppLifecycleState.resumed ||
        ModalRoute.of(context)?.isCurrent != true ||
        opening?.isCompleted == false ||
        Navigator.of(context).userGestureInProgress) {
      return;
    }
    if (reporting) {
      again = true;
      return;
    }
    final box = viewport.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final bounds = box.localToGlobal(Offset.zero) & box.size;
    final ids = <int>[];
    visibleRows.removeWhere((mid, key) {
      final node = key.currentContext?.findRenderObject();
      if (node is! RenderBox || !node.attached || !node.hasSize) return true;
      if (reported.contains(mid) || !messages.containsKey(mid)) return false;
      final overlap = bounds.intersect(
        node.localToGlobal(Offset.zero) & node.size,
      );
      if (!overlap.isEmpty &&
          overlap.height >= math.min(node.size.height * .5, 32.0)) {
        ids.add(mid);
      }
      return false;
    });
    if (ids.isEmpty) return;
    ids.sort();
    reporting = true;
    final session = widget.session;
    try {
      await api
          .call('viewMessages', {
            'chat_id': id,
            'source': {'@type': 'messageSourceChatHistory'},
            'message_ids': ids,
            'force_read': true,
          })
          .timeout(const Duration(seconds: 10));
      reported.addAll(ids);
      failures = 0;
      retryRead?.cancel();
      final chat = session.chats[id] ?? widget.chat;
      if (chat['is_marked_as_unread'] == true) {
        await api.call('toggleChatIsMarkedAsUnread', {
          'chat_id': id,
          'is_marked_as_unread': false,
        });
      }
    } catch (_) {
      if (mounted) {
        failures++;
        retryRead?.cancel();
        retryRead = Timer(
          Duration(seconds: 1 << math.min(5, failures - 1)),
          () {
            if (mounted) {
              reportVisible();
            }
          },
        );
      }
    } finally {
      reporting = false;
      if (again && mounted) {
        again = false;
        checkViews();
        WidgetsBinding.instance.scheduleFrame();
      }
    }
  }

  Widget content(BuildContext c, Json m) {
    final data = m['content'];
    if (data['@type'] == 'messageChatHasProtectedContentToggled') {
      return Text(
        data['new_has_protected_content'] == true
            ? tr(c, 'Inhaltsschutz aktiv', 'Content protected')
            : tr(c, 'Inhaltsschutz aufgehoben', 'Protection disabled'),
      );
    }
    if (data['@type'] == 'messageChatHasProtectedContentDisableRequested') {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr(
              c,
              'Anfrage zum Aufheben des Inhaltsschutzes',
              'Request to disable protection',
            ),
          ),
          if (!m['is_outgoing'] && data['is_expired'] == false)
            Wrap(
              children: [
                for (final yes in [false, true])
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => run(() => api.decide(id, m['id'], yes)),
                    child: Text(
                      yes
                          ? tr(c, 'Zustimmen', 'Approve')
                          : tr(c, 'Ablehnen', 'Reject'),
                    ),
                  ),
              ],
            ),
        ],
      );
    }
    if (data['@type'] == 'messageDice') {
      return diceMessage(widget.session, data);
    }
    if (expiredMedia(data) || timedMedia(m) && data['@type'] != 'messagePhoto' &&
        data['@type'] != 'messageVideo') {
      return const SizedBox.shrink();
    }
    if (m['content']['@type'] == 'messageVoiceNote') return speech(m);
    if (translations[m['id']] != null) return Text(translations[m['id']]!);
    final text = data['text'] ?? data['caption'];
    if (text is Json && (text['text'] ?? '').isNotEmpty) {
      return RichMessage(
        text,
        session: widget.session,
        photoChat:
            data['caption'] != null ||
                data['link_preview'] != null ||
                (m['sender_id'] != null &&
                    widget.session.sender(m['sender_id'])?['type']?['@type'] ==
                        'userTypeBot')
            ? id
            : null,
        photoOwn: m['is_outgoing'] == true,
        onMessageHold: (point) => run(() => menu(m, point)),
      );
    }
    if ([
      'messagePhoto',
      'messageSticker',
      'messageDocument',
      'messageAnimation',
      'messageVideo',
    ].contains(data['@type'])) {
      return const SizedBox.shrink();
    }
    return Text(summary(m));
  }

  Json? pinned;
  int pinCount = 0;
  String get translationKey => 'translation-$id';
  Json get languageSettings =>
      widget.session.preferences.options[translationKey] as Json? ?? {};
  late String? target = languageSettings.isEmpty
      ? widget.language
      : languageSettings['enabled'] == true
      ? languageSettings['code']
      : null;
  Future<void> translationMenu() async {
    final data = Map<String, dynamic>.from(languageSettings);
    data['code'] ??= target ?? 'en';
    data['enabled'] ??= target != null;
    data['auto'] ??= false;
    await glassSheet<void>(
      context: context,
      framed: true,
      builder: (ctx) => StatefulBuilder(
        builder: (c, update) {
          String t(String de, String en) => tr(c, de, en);
          void apply(String key, dynamic value) {
            if (!mounted) return;
            update(() => data[key] = value);
            if (data['auto'] != true) {
              data['through'] = messages.keys.fold<int>(0, math.max);
            }
            widget.session.preferences.set(
              translationKey,
              Map<String, dynamic>.of(data),
            );
            changeLanguage(data['enabled'] == true ? data['code'] : null);
          }

          return SafeArea(
            child: Glass(
              SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    sheetOption(
                      SwitchListTile(
                        title: Text(t('Übersetzung', 'Translation')),
                        value: data['enabled'],
                        onChanged: (v) => apply('enabled', v),
                      ),
                    ),
                    sheetOption(
                      ListTile(
                        leading: const Icon(Icons.language),
                        title: Text(t('Zielsprache', 'Target language')),
                        trailing: GlassDropdown<String>(
                          value: data['code'],
                          items: [
                            for (final v in <String>{
                              data['code'],
                              'de',
                              'en',
                              'fr',
                              'it',
                              'es',
                              'tr',
                              'ar',
                              'nl',
                              'pl',
                              'ru',
                              'uk',
                              'pt',
                              'sv',
                              'el',
                              'ja',
                              'zh',
                              'ko',
                            })
                              DropdownMenuItem(
                                value: v,
                                child: Text(v.toUpperCase()),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) apply('code', v);
                          },
                        ),
                      ),
                    ),
                    sheetOption(
                      SwitchListTile(
                        title: Text(
                          t(
                            'Eingehende Nachrichten automatisch übersetzen',
                            'Automatically translate incoming messages',
                          ),
                        ),
                        value: data['auto'],
                        onChanged: data['enabled'] == true
                            ? (v) => apply('auto', v)
                            : null,
                      ),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.undo),
                      label: Text(
                        t('Originalnachrichten anzeigen', 'Show originals'),
                      ),
                      onPressed: () {
                        apply('enabled', false);
                        Navigator.pop(c);
                      },
                    ),
                  ],
                ),
              ),
              opacity: 1,
            ),
          );
        },
      ),
    );
  }

  int epoch = 0;
  bool translating = false;
  int? members;
  Future<void> meta() async {
    try {
      final p = await api.call('getChatPinnedMessage', {'chat_id': id});
      if (mounted) {
        setState(() {
          pinned = p;
          pinCount = 1;
        });
      }
      try {
        final count = await api.call('getChatMessageCount', {
          'chat_id': id,
          'filter': {'@type': 'searchMessagesFilterPinned'},
          'return_local': false,
        });
        if (mounted &&
            identical(pinned, p) &&
            count['count'] is int &&
            count['count'] > 0) {
          setState(() => pinCount = count['count']);
        }
      } catch (_) {}
    } catch (_) {
      if (mounted) setState(() => pinned = null);
    }
    final type = widget.chat['type'];
    if (type['supergroup_id'] == null && type['basic_group_id'] == null) return;
    try {
      final info = await api.call(
        type['supergroup_id'] == null ? 'getBasicGroup' : 'getSupergroup',
        {
          if (type['supergroup_id'] != null)
            'supergroup_id': type['supergroup_id']
          else
            'basic_group_id': type['basic_group_id'],
        },
      );
      if (mounted) setState(() => members = info['member_count']);
      final admins = await api.call('getChatAdministrators', {'chat_id': id});
      if (mounted) {
        setState(
          () => widget.session.administrators[id] = {
            for (final a in admins['administrators']) a['user_id']: a,
          },
        );
      }
    } catch (_) {}
  }

  void changeLanguage(String? code) {
    setState(() {
      target = code;
      attempted.clear();
      epoch++;
      translations.clear();
    });
    translate();
  }

  final attempted = <int>{};
  Future<void> translate() async {
    if (translating || target == null) return;
    translating = true;
    final token = epoch;
    try {
      while (mounted && token == epoch) {
        final ids =
            messages.keys
                .where(
                  (mid) =>
                      messages[mid]?['is_outgoing'] != true &&
                      (languageSettings.isEmpty ||
                          languageSettings['auto'] == true ||
                          mid <= (languageSettings['through'] ?? 0)) &&
                      !attempted.contains(mid) &&
                      !translations.containsKey(mid) &&
                      (messages[mid]?['content']['text'] != null ||
                          messages[mid]?['content']['caption'] != null),
                )
                .toList()
              ..sort((a, b) => b.compareTo(a));
        if (ids.isEmpty) break;
        final mid = ids.first;
        attempted.add(mid);
        final data = await api.call('translateMessageText', {
          'chat_id': id,
          'message_id': mid,
          'to_language_code': target,
          'tone': '',
        });
        if (mounted && token == epoch && messages.containsKey(mid)) {
          setState(() => translations[mid] = data['text']);
        }
      }
    } catch (e) {
      if (mounted && token == epoch) {
        setState(() {
          error = e.toString();
          target = null;
          translations.clear();
        });
      }
    } finally {
      translating = false;
      if (token != epoch) {
        attempted.clear();
        translate();
      }
    }
  }

  void openPhotos(Json selected) {
    final files = <Json>[];
    int? start;
    final sorted = messages.keys.toList()..sort();
    for (final key in sorted) {
      final m = messages[key]!;
      final Json d = m['content'];
      if (timedMedia(m) || d['is_secret'] == true ||
          (d['has_spoiler'] == true && m != selected)) {
        continue;
      }
      final Json? file = switch (d['@type']) {
        'messagePhoto' => best(d['photo']),
        'messageVideo' => {'chatVideo': d['video']},
        _ => null,
      };
      if (file == null) continue;
      if (m == selected) start = files.length;
      files.add({...file, 'sourceChat': m['chat_id'], 'sourceMessage': key});
    }
    if (start == null) return;
    final index = start;
    Navigator.push(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => Portraits(
          widget.session,
          files,
          index,
          false,
          null,
          onForward: (mid) => forward([mid]),
        ),
      ),
    );
  }

  void openProfile() {
    final uid = widget.chat['type']['user_id'];
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => uid != null
            ? Profile(widget.session, uid)
            : GroupProfile(widget.session, widget.chat, translationMenu),
      ),
    );
  }

  Future<void> search([String? filter]) async {
    final hit = await Navigator.push<Json>(
      context,
      MaterialPageRoute(
        builder: (_) => Search(widget.session, chat: id, startFilter: filter),
      ),
    );
    if (mounted && filter == 'Pinned') meta();
    if (hit != null && mounted) findOriginal(hit['id']);
  }

  Widget backControl(BuildContext context) {
    final session = widget.session, chat = widget.chat;
    return Glass(
      IconButton(
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        icon: ListenableBuilder(
          listenable: session,
          builder: (_, _) {
            final unread = session.chats.values
                .where(
                  (v) =>
                      v['id'] != chat['id'] &&
                      v['unread_count'] is int &&
                      v['unread_count'] > 0,
                )
                .length;
            return Badge.count(
              count: unread,
              isLabelVisible: unread > 0,
              child: const Icon(Icons.arrow_back_ios_new, size: 19),
            );
          },
        ),
        onPressed: () => Navigator.maybePop(context),
      ),
    );
  }

  Widget header(BuildContext c) {
    final s = widget.session;
    final chat = s.chats[id] ?? widget.chat;
    final uid = chat['type']['user_id'];
    final online = s.online[id];
    final muted = (chat['notification_settings']?['mute_for'] ?? 0) > 0;
    final sub = [
      if (s.isBlocked(uid)) tr(c, '⛔ Von dir blockiert', '⛔ Blocked by you'),
      if (uid != null && id != s.me?['id']) presence(c, s.sender(user(uid))),
      if ((members ?? 0) > 0)
        '$members ${members == 1 ? tr(c, "Mitglied", "member") : tr(c, "Mitglieder", "members")}',
      if ((online ?? 0) > 0) '$online online',
    ].join(' · ');
    final photo = firstObject(pinned?['content']?['photo']?['sizes'])?['photo'];
    final mode = s.preferences.classic
        ? 'Clean'
        : s.preferences.options['header'];
    final dense = (s.preferences.options['density'] ?? 'compact') == 'compact';
    final compact = mode == 'Compact', lux = mode == 'Luxury 3D';
    Widget action(Widget child) =>
        lux ? Glass(child, radius: 24, metal: true) : child;
    final controls = <Widget>[
      action(
        Builder(
          builder: (anchor) => IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.more_vert),
            onPressed: () => chatDropdown(
              anchor,
              s,
              chat,
              admin,
              protection: uid == null ? null : changeProtection,
              translation: translationMenu,
              searchChat: () => search(),
            ),
          ),
        ),
      ),
      if (admin && chat['type']['supergroup_id'] != null)
        action(
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Log',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(
              c,
              MaterialPageRoute(builder: (_) => EventLog(s, id)),
            ),
          ),
        ),
      if (admin && chat['type']['is_channel'] != true)
        action(
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: tr(c, 'Benutzernachrichten', 'View User Messages'),
            icon: const Icon(Icons.person_search),
            onPressed: () => Navigator.push(
              c,
              MaterialPageRoute(builder: (_) => MemberSearch(s, id)),
            ),
          ),
        ),
    ];
    return Finish(
      trim: trimOf(s.preferences),
      soft: Finish.matte(c),
      transparency:
          ((s.preferences.options["glassTransparency"] as num?) ?? 45) / 100,
      bubbles: Finish.orbs(c),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(7, 4, 7, 3),
        child: Column(
          children: [
            ChatDimensions(
              s.preferences,
              header: true,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 4,
                  children: [
                    backControl(c),
                    Expanded(
                      child: GestureDetector(
                        onTap: openProfile,
                        child: Glass(
                          Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: compact
                                  ? 3
                                  : dense
                                  ? 5
                                  : 8,
                              horizontal: 7,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Avatar(s, chat, size: compact ? 30 : 36),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: _ChatTitle(
                                              id == s.me?['id']
                                                  ? 'mancSpace'
                                                  : chat['title'],
                                              dimensionValue(s.preferences, 'headerNameSize'),
                                            ),
                                          ),
                                          if (muted)
                                            const Icon(
                                              Icons.volume_off_outlined,
                                              size: 15,
                                            ),
                                        ],
                                      ),
                                      ValueListenableBuilder<int>(
                                        valueListenable: s.typingRevision,
                                        builder: (context, _, _) {
                                          final writers = s.typingUsers(id);
                                          final typing = writers.isNotEmpty;
                                          if (!typing && sub.isEmpty) {
                                            return const SizedBox.shrink();
                                          }
                                          String label = sub;
                                          if (typing) {
                                            final name = s.users[writers.first]?['first_name'] ?? '';
                                            if (uid != null) {
                                              label = tr(c, 'schreibt …', 'typing …');
                                            } else if (writers.length > 1) {
                                              label = tr(c, '${writers.length} Personen schreiben …',
                                                  '${writers.length} people typing …');
                                            } else {
                                              label = tr(c,
                                                  '${name == '' ? 'Jemand' : name} schreibt …',
                                                  '${name == '' ? 'Someone' : name} is typing …');
                                            }
                                          }
                                          return Text(
                                            label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: dimensionValue(s.preferences, 'headerStatusSize'),
                                              color: typing ? Theme.of(context).colorScheme.primary : null,
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          headerAlpha: headerAlpha(s.preferences),
                          color: s.preferences.color('headTone'),
                        ),
                      ),
                    ),
                    ...controls,
                  ],
                ),
              ),
            ),
            if (voiceId(chat)!=0) VoiceBanner(s,chat,voiceId(chat),key:ValueKey(voiceId(chat))),
            if (pinned != null)
              Glass(
                Row(
                  children: [
                    const SizedBox(width: 8),
                    for (int i = 0; i < pinCount.clamp(1, 4); i++)
                      Container(
                        width: 2,
                        height: 30,
                        margin: const EdgeInsets.only(right: 2),
                        color: Theme.of(c).colorScheme.primary
                            .withValues(alpha: i == 0 ? 1 : .35),
                      ),
                    const SizedBox(width: 5),
                    if (photo != null &&
                        pinned!['content']['has_spoiler'] != true &&
                        pinned!['content']['is_secret'] != true)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InkWell(
                          onTap: () => findOriginal(pinned!['id'], glow: false),
                          child: RemoteImage(s, photo, size: 32),
                        ),
                      ),
                    Expanded(
                      child: InkWell(
                        onTap: () => findOriginal(pinned!['id'], glow: false),
                        onLongPress: () => search('Pinned'),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${tr(c, "Angeheftete Nachricht", "Pinned message")}${pinCount > 1 ? " · 1/$pinCount" : ""}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              summary(pinned),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('pinned-list'),
                      tooltip: tr(
                        c,
                        'Angeheftete Nachrichten',
                        'Pinned messages',
                      ),
                      style: IconButton.styleFrom(
                        side: BorderSide.none,
                        backgroundColor: Colors.transparent,
                        minimumSize: Size(44, compact ? 32 : 44),
                        padding: EdgeInsets.zero,
                        foregroundColor: Theme.of(c).colorScheme.primary,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.list),
                      onPressed: () => search('Pinned'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> changeProtection() async {
    final protect = widget.chat['has_protected_content'] == false;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (c) => GlassAlert(
        title: Text(
          tr(c, 'Telegram-Inhaltsschutz', 'Telegram content protection'),
        ),
        content: Text(
          protect
              ? tr(
                  c,
                  'Premium erforderlich. Sperrt auch Weiterleitungen an Bots wie Muvy, Speichern und Kopieren.',
                  'Requires Premium. Also blocks forwarding to bots like Muvy, saving and copying.',
                )
              : tr(
                  c,
                  'Schutz aufheben oder die Zustimmung dazu anfragen? Telegram entscheidet, ob eine Anfrage nötig ist.',
                  'Disable protection or request approval? Telegram determines whether approval is required.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(tr(c, 'Abbrechen', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr(c, 'Weiter', 'Continue')),
          ),
        ],
      ),
    );
    if (accepted == true && mounted) {
      await run(() => api.protection(id, protect));
    }
  }

  final picked = <int>{};
  final translations = <int, String>{};
  final transcripts = <int>{};
  bool admin = false, approveRequests = false;
  int replyGeneration = 0;
  Future<void> startReply(Json m) async {
    final generation = ++replyGeneration;
    try {
      final props = await api.call('getMessageProperties', {
        'chat_id': id,
        'message_id': m['id'],
      });
      if (!mounted ||
          generation != replyGeneration ||
          !messages.containsKey(m['id'])) {
        return;
      }
      if (props['can_be_replied'] != true) {
        throw StateError('unavailable');
      }
      setState(() => reply = m['id']);
    } catch (_) {
      if (mounted && generation == replyGeneration) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(context, 'Antwort nicht verfügbar', 'Reply unavailable'),
            ),
          ),
        );
      }
    }
  }

  int? reply;
  Timer? timer;
  String lastInput = '';
  void saveDraft() {
    timer?.cancel();
    timer = null;
    if (editing != null) return;
    widget.session.outbox.write(widget.chat, input.text);
  }

  void settleText(String expected, String replacement) {
    if (!mounted || editing != null) return;
    if (input.text == expected) {
      input.value = TextEditingValue(
        text: replacement,
        selection: TextSelection.collapsed(offset: replacement.length),
      );
      if (replacement.isEmpty) {
        widget.session.outbox.cleared[id] = expected;
      }
    }
    saveDraft();
  }

  Json? writingRole;
  Future<void> checkAdmin() async {
    if (![
      'chatTypeBasicGroup',
      'chatTypeSupergroup',
    ].contains(widget.chat['type']['@type'])) {
      return;
    }
    try {
      final member = await api.call('getChatMember', {
        'chat_id': id,
        'member_id': user(widget.session.me!['id']),
      });
      if (mounted) {
        writingRole = member['status'];
        approveRequests = allowed(member['status'], 'can_invite_users');
        if (approveRequests) unawaited(syncRequests(widget.session, id));
        setState(
          () => admin = [
            'chatMemberStatusAdministrator',
            'chatMemberStatusCreator',
          ].contains(member['status']['@type']),
        );
      }
    } catch (_) {
      if (mounted) setState(() => admin = false);
    }
  }

  List reactions(Json m) =>
      m['interaction_info']?['reactions']?['reactions'] ?? [];
  Widget? reactionStrip(BuildContext c, Json m) {
    final rows = reactions(m);
    if (rows.isEmpty) return null;
    final visible =
        m['interaction_info']?['reactions']?['can_get_added_reactions'] == true;
    void people() => glassSheet(
      context: c,
      framed: true,
      builder: (_) => ReactionPeople(widget.session, m),
    );
    return Wrap(
      spacing: 5,
      runSpacing: 1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final r in rows)
          Builder(
            builder: (_) {
              final Json type = r['type'];
              final String? emoji = type['emoji'];
              final custom = type['custom_emoji_id'];
              final VoidCallback? toggle = emoji == null && custom == null
                  ? null
                  : () => run(() => react(m, emoji ?? '', custom: custom));
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: toggle,
                onLongPress: visible ? people : null,
                child: _ReactionSenders(
                  key: ValueKey((widget.session, id, m['id'], emoji, custom,
                      r['total_count'], visible, r['is_chosen'], r['used_sender_id'].toString(),
                      r['recent_sender_ids'].toString())),
                  session: widget.session,
                  message: m,
                  reaction: r,
                  allowed: visible,
                  builder: (senders) => MessageReactionLabel(
                  reactionName(type),
                  r['total_count'],
                  chosen: r['is_chosen'] == true,
                  session: widget.session,
                  senders: senders,
                  sticker: custom == null
                      ? null
                      : SizedBox.square(
                          dimension: 16,
                          child: FittedBox(
                            child: StatusSticker(widget.session, {
                              'type': type,
                            }, key: ValueKey(custom)),
                          ),
                        ),
                ),
                ),
              );
            },
          ),
      ],
    );
  }

  Future<void> react(Json m, String emoji, {int? custom}) async {
    String normal(String? v) => (v ?? '').replaceAll('\uFE0F', '');
    bool matches(dynamic x) => custom != null
        ? x['custom_emoji_id'] == custom
        : normal(x['emoji']) == normal(emoji);
    final chosen = reactions(m).where((r) => r['is_chosen'] == true);
    final remove = chosen.any((r) => matches(r['type']));
    final available = widget.session.chats[id]?['available_reactions'];
    if (!remove &&
        available?['@type'] == 'chatAvailableReactionsSome' &&
        !(available['reactions'] as List).any(matches)) {
      throw StateError(
        tr(context, 'Reaktion nicht erlaubt', 'Reaction unavailable'),
      );
    }
    final type =
        chosen.map((r) => r['type']).where(matches).firstOrNull ??
        (available?['reactions'] as List?)?.where(matches).firstOrNull ??
        (custom != null
            ? {'@type': 'reactionTypeCustomEmoji', 'custom_emoji_id': custom}
            : {'@type': 'reactionTypeEmoji', 'emoji': normal(emoji)});
    await api.call(remove ? 'removeMessageReaction' : 'addMessageReaction', {
      'chat_id': id,
      'message_id': m['id'],
      'reaction_type': type,
    });
  }

  Future<void> forward(
    List<int> ids, {
    bool copy = false,
    bool save = false,
  }) async {
    if (ids.any(
      (mid) => [
        'messageLocation',
        'messageVenue',
      ].contains(messages[mid]?['content']?['@type']),
    )) {
      throw FormatException(
        tr(
          context,
          'Standorte können nicht weitergeleitet werden.',
          'Location forwarding is disabled.',
        ),
      );
    }
    final targets = save
        ? {
            (await api.call('createPrivateChat', {
                  'user_id': widget.session.me!['id'],
                }))['id']
                as int,
          }
        : await Navigator.push<Set<int>>(
            context,
            MaterialPageRoute(builder: (_) => Recipients(widget.session)),
          );
    if (targets == null) return;
    for (final target in targets) {
      await api.forward(id, target, ids, copy: copy);
    }
    picked.clear();
  }

  Future<void> menu(Json m, Offset anchor) async {
    final mid = m['id'];
    final args = {'chat_id': id, 'message_id': mid};
    final props = await api.call('getMessageProperties', args);
    if (!mounted) return;
    final text = m['content']['@type'] == 'messageText';
    final choices = <String, String>{
      if (m['is_outgoing'] == true &&
          props['can_get_read_date'] == true &&
          widget.chat['type']?['@type'] == 'chatTypePrivate')
        'readDate': tr(context, 'Lesezeit anzeigen', 'Show read time'),
      if (readerMenu(widget.chat['type'], m) &&
          props['can_get_viewers'] == true &&
          (members ?? 0) > 0 &&
          members! < 100)
        'viewers': tr(context, 'Gelesen von', 'Read by'),
      if (props['can_be_replied'] == true)
        'reply': tr(context, 'Antworten', 'Reply'),
      if (text &&
          !contentLocked &&
          props['can_be_copied'] == true &&
          widget.chat['has_protected_content'] == false)
        'copy': tr(context, 'Kopieren', 'Copy'),
      // A Telegram reference grants no access to the message content.
      if (props['can_get_link'] == true &&
          const {
            'chatTypeSupergroup',
            'chatTypeBasicGroup',
          }.contains(widget.chat['type']['@type']))
        'link': tr(context, 'Link kopieren', 'Copy link'),
      if (text && widget.chat['type']['@type'] != 'chatTypeSecret')
        'translate': translations.containsKey(mid)
            ? tr(context, 'Original anzeigen', 'Show original')
            : tr(context, 'Mit Telegram übersetzen', 'Translate via Telegram'),
      if (text &&
          m['is_outgoing'] == true &&
          props['can_be_edited'] == true &&
          editing == null)
        'edit': tr(context, 'Bearbeiten', 'Edit'),
      if (props['can_be_pinned'] == true)
        'pin': m['is_pinned'] == true
            ? tr(context, 'Anheftung lösen', 'Unpin')
            : tr(context, 'Anheften', 'Pin'),
      if (!contentLocked && props['can_be_forwarded'] == true) ...{
        'forward': tr(context, 'Weiterleiten', 'Forward'),
        if (props['can_be_copied'] == true)
          'asCopy': tr(context, 'Als Kopie', 'Forward as Copy'),
        'save': tr(context, 'Speichern', 'Save'),
      },
      if ((!contentLocked && props['can_be_forwarded'] == true) ||
          props['can_be_deleted_for_all_users'] == true)
        'select': tr(context, 'Auswählen', 'Select'),
      if (widget.chat['can_be_reported'] == true && m['is_outgoing'] == false)
        'report': tr(context, 'Melden', 'Report'),
      if (props['can_be_deleted_only_for_self'] == true)
        'delete': tr(context, 'Für mich löschen', 'Delete for me'),
      if (props['can_be_deleted_for_all_users'] == true)
        'revoke': tr(context, 'Für alle löschen', 'Delete for everyone'),
    };
    final content = m['content'];
    final sticker = content['@type'] == 'messageSticker';
    if (sticker) {
      choices.removeWhere(
        (k, v) => !{
          'reply',
          'link',
          'forward',
          'save',
          'delete',
          'revoke',
        }.contains(k),
      );
    }
    if (!contentLocked &&
        content['is_secret'] != true &&
        (props['can_be_saved'] == true || props['can_be_forwarded'] == true)) {
      if (sticker) choices['favorite'] = 'Zu Lieblingsstickern hinzufügen';
      if (content['@type'] == 'messageAnimation') {
        choices['favorite'] = 'Zur GIF-Sammlung hinzufügen';
      }
      if (content['@type'] == 'messagePhoto' && props['can_be_saved'] == true) {
        choices['save'] = 'Speichern';
      }
    }
    final action = await actionMenu(
      context,
      anchor,
      choices,
      quick(widget.session.preferences).where((emoji) {
        final allowed = widget.session.chats[id]?['available_reactions'];
        return allowed?['@type'] != 'chatAvailableReactionsSome' ||
            (allowed['reactions'] as List).any((x) => x['emoji'] == emoji) ||
            reactions(m).any(
              (x) => x['is_chosen'] == true && x['type']?['emoji'] == emoji,
            );
      }).toList(),
    );
    if (action == null || !mounted) return;
    if (contentLocked &&
        const {
          'copy',
          'asCopy',
          'forward',
          'favorite',
          'save',
        }.contains(action)) {
      return;
    }
    switch (action) {
      case 'favorite':
        await toggleMedia(
          context,
          widget.session,
          content[sticker ? 'sticker' : 'animation'],
          !sticker,
          onlyAdd: true,
        );
      case 'readDate':
        await showReadDate(context, widget.session, m);
      case 'viewers':
        await showReaders(
          context,
          widget.session,
          m,
          props['can_get_viewers'] == true,
        );
      case 'reply':
        reply = mid;
      case 'link':
        final current = await api.call('getMessageProperties', args);
        if (!mounted ||
            current['can_get_link'] != true ||
            removed.contains(mid)) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  tr(
                    context,
                    'Nachrichtenlink nicht verfügbar',
                    'Message link unavailable',
                  ),
                ),
              ),
            );
          }
          return;
        }
        final result = await api.call('getMessageLink', {
          ...args,
          'media_timestamp': 0,
          'checklist_task_id': 0,
          'poll_option_id': '',
          'for_album': false,
          'in_message_thread': false,
        });
        final url = result['link'];
        if (url is! String || url.trim().isEmpty) {
          throw const FormatException('Telegram link unavailable');
        }
        if (!mounted || removed.contains(mid)) return;
        await Clipboard.setData(ClipboardData(text: url.trim()));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              duration: const Duration(milliseconds: 1400),
              content: Text(
                tr(context, 'Nachrichtenlink kopiert', 'Message link copied'),
              ),
            ),
          );
        }
      case 'copy':
        await Clipboard.setData(ClipboardData(text: body(m)));
      case 'translate':
        if (translations.remove(mid) == null) {
          final r = await api.call('translateMessageText', {
            ...args,
            'to_language_code':
                languageSettings['code'] ??
                Localizations.localeOf(context).languageCode,
            'tone': '',
          });
          translations[mid] = r['text'];
        }
      case 'edit':
        saveDraft();
        beforeEdit = input.value;
        savedEntities = List.of(input.entities);
        editing = mid;
        final old = body(m);
        input.load(
          TextEditingValue(
            text: old,
            selection: TextSelection.collapsed(offset: old.length),
          ),
          (m['content']['text']['entities'] as List? ?? []).cast<Json>(),
        );
      case 'pin':
        await api.call(
          m['is_pinned'] == true ? 'unpinChatMessage' : 'pinChatMessage',
          args,
        );
        await meta();
      case 'select':
        picked.add(mid);
      case 'forward':
      case 'asCopy':
      case 'save':
        if (action == 'save' && content['@type'] == 'messagePhoto') {
          final choice = await actionMenu(context, anchor, {
            if (!contentLocked && props['can_be_forwarded'] == true)
              'save': 'In mancSpace speichern',
            if (props['can_be_saved'] == true &&
                content['is_secret'] != true &&
                !contentLocked)
              'gallery': 'In der Galerie speichern',
          }, []);
          if (choice == null || !mounted) return;
          if (choice == 'gallery') {
            await saveGallery(widget.session, m);
            return;
          }
        }
        await forward([mid], copy: action == 'asCopy', save: action == 'save');
      case 'report':
        await report(context, widget.session, id, ids: [mid]);
      case 'revoke':
        await removeMessages(context, widget.session, widget.chat, [m]);
      case 'delete':
        if (await confirm(context, '${choices[action]}?')) {
          await api.call('deleteMessages', {
            'chat_id': id,
            'message_ids': [mid],
            'revoke': action == 'revoke',
          });
        }
      default:
        final emoji = action == 'r+'
            ? await glassSheet<String>(
                context: context,
                builder: (ctx) => SafeArea(
                  child: Glass(
                    EmojiLibrary(
                      widget.session.preferences,
                      (e) => Navigator.pop(ctx, e),
                    ),
                  ),
                ),
              )
            : action.substring(1);
        if (emoji != null && emoji.isNotEmpty) await react(m, emoji);
    }
  }

  Widget speech(Json m) {
    final result = m['content']['voice_note']['speech_recognition_result'];
    final mid = m['id'];
    final open = transcripts.contains(mid);
    final full = result?['text'] as String?;
    final lang = target ?? 'de';
    final cache = (mid as int, lang);
    return Column(
      children: [
        TextButton.icon(
          icon: const Icon(Icons.subtitles),
          label: Text(
            open
                ? tr(context, 'Weniger anzeigen', 'Show less')
                : tr(context, 'Als Text anzeigen', 'Show as text'),
          ),
          onPressed: () => run(() async {
            if (transcripts.remove(mid)) return;
            if (result == null ||
                result['@type'] == 'speechRecognitionResultError') {
              final args = {'chat_id': id, 'message_id': mid};
              if ((await api.call(
                    'getMessageProperties',
                    args,
                  ))['can_recognize_speech'] !=
                  true) {
                throw StateError(
                  'Telegram bietet für diese Nachricht keine Transkription an.',
                );
              }
              await api.call('recognizeSpeech', args);
            }
            transcripts.add(mid);
          }),
        ),
        if (!open && full == null)
          Text(
            tr(
              context,
              'Spracherkennung durch Telegram beim Antippen',
              'Telegram processes audio on request',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        if (open) ...[
          transcriptText(
            full ??
                result?['partial_text'] ??
                (result?['error'] != null
                    ? 'Transkription fehlgeschlagen. Zum Wiederholen erneut öffnen.'
                    : '…'),
          ),
          if (full != null && full.isNotEmpty)
            if (noteTranslations.containsKey(cache))
              transcriptText(noteTranslations[cache]!)
            else
              TextButton.icon(
                icon: const Icon(Icons.translate),
                label: Text('Telegram · $lang'),
                onPressed: () => run(() async {
                  final response = await api.call('translateText', {
                    'text': {
                      '@type': 'formattedText',
                      'text': full,
                      'entities': [],
                    },
                    'to_language_code': lang,
                    'tone': '',
                  });
                  if (messages[mid]?['content']?['voice_note']?['speech_recognition_result']?['text'] ==
                      full) {
                    noteTranslations[cache] = response["text"];
                  }
                }),
              ),
        ],
      ],
    );
  }

  final noteTranslations = <(int, String), String>{};
  final messages = <int, Json>{};
  final input = EntityInput();
  int? editing;
  TextEditingValue? beforeEdit;
  List<Json> savedEntities = [];
  void stopEdit() {
    if (editing == null) return;
    input.load(beforeEdit!, savedEntities);
    beforeEdit = null;
    editing = null;
  }

  late final int id = widget.chat['id'];
  late final api = widget.session.api;
  late final StreamSubscription<Json> sub;
  String? error;
  bool busy = false, done = false;
  final removed = <int>{};
  Future<void> run(Future<void> Function() fn) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await fn();
    } catch (e) {
      if (mounted && writeDenied(e)) {
        unawaited(checkAdmin());
        await writeNotice(context, widget.chat);
      } else {
        error = e.toString();
      }
    }
    if (mounted) {
      setState(() => busy = false);
      if (reloadHead) {
        reloadHead = false;
        load();
        return;
      }
      if (locating || initialJump || (!done && !failedLoad && historyLoaded)) {
        scheduleFill();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.showTranslation) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) translationMenu();
      });
    }
    WidgetsBinding.instance.addObserver(this);
    historyScroll.addListener(() {
      checkViews();
      updateLatestButton();
      if (!initialJump && !locating) {
        if (newerCursor != null && historyScroll.position.extentBefore < 90) {
          unawaited(loadNewer());
        }
        fill();
      }
    });
    unawaited(refreshHearts());
    if (widget.mention || widget.reaction) {
      unawaited(nextMention(heart: widget.reaction));
    }
    final openingChat = widget.session.chats[id] ?? widget.chat;
    if ((isGroupRoom || !openAtLatest) &&
        widget.highlight == null &&
        !widget.fromAlert &&
        !widget.mention &&
        !widget.reaction &&
        (openingChat['unread_count'] ?? 0) > 0 &&
        openingChat['last_read_inbox_message_id'] is int) {
      unreadBoundary = openingChat['last_read_inbox_message_id'];
    }
    final last = widget.highlight;
    if (last != null) {
      if (!widget.fromAlert) preparePulse(last);
      jumpTarget = last;
      locating = true;
    }
    checkAdmin();
    meta();
    final box = widget.session.outbox;
    box.editors[id] = settleText;
    input.text = lastInput = box.draft(widget.session.chats[id] ?? widget.chat);
    input.addListener(() {
      if (input.text == lastInput) return;
      lastInput = input.text;
      if (editing != null) return;
      timer?.cancel();
      timer = Timer(const Duration(milliseconds: 600), saveDraft);
    });
    sub = widget.session.updates.listen((u) {
      if (!mounted) {
        return;
      }
      if (u['@type'] == 'updateChatHasProtectedContent' && u['chat_id'] == id) {
        setState(
          () =>
              widget.chat['has_protected_content'] = u['has_protected_content'],
        );
      }
      final updatedRole = requestRoleUpdate(widget.chat, u);
      if (u['@type'] == 'updateChatPermissions' && u['chat_id'] == id) {
        setState(() => widget.chat['permissions'] = u['permissions']);
      }
      if (updatedRole != null) {
        setState(() => writingRole = updatedRole);
        final permitted = allowed(updatedRole, 'can_invite_users');
        if (permitted != approveRequests) {
          setState(() => approveRequests = permitted);
          if (permitted) unawaited(syncRequests(widget.session, id));
        }
      }
      final m = u['message'];
      if (m != null && m is! Json) {
        return;
      }
      if ((m?['chat_id'] ?? u['chat_id']) != id) return;
      switch (u['@type']) {
        case 'updateMessageSendFailed':
        case 'updateMessageSendSucceeded':
          if (writeDenied(u['error']?['message'])) {
            unawaited(writeNotice(context, widget.chat));
            unawaited(checkAdmin());
          }
          messages.remove(u['old_message_id']);
          removed.add(u['old_message_id']);
          messages[m['id']] = m;
        case 'updateNewMessage':
          if (hiddenMembership(m['content'], m['sender_id'])) return;
          if (m['is_outgoing'] == true &&
              unreadBoundary == null &&
              !locating &&
              !initialJump) {
            latest();
          } else if (showLatest && !messages.containsKey(m['id'])) {
            buffered.add(m['id']);
          }
          messages[m['id']] = m;
          followNewHead();
        case 'updateDeleteMessages':
          // Local cache eviction isn't a Telegram deletion or loss of access.
          if (u['from_cache'] == true && u['is_permanent'] != true) return;
          for (final mid in u['message_ids']) {
            picked.remove(mid);
            translations.remove(mid);
            transcripts.remove(mid);
            noteTranslations.removeWhere((k, v) => k.$1 == mid);
            buffered.remove(mid);
            messages.remove(mid);
            if (editing == mid) stopEdit();
            if (reply == mid) {
              reply = null;
              replyGeneration++;
            }
            removed.add(mid);
          }
        case 'updateMessageUnreadReactions':
          final mid = u['message_id'];
          messages[mid]?['unread_reactions'] = u['unread_reactions'];
          if ((u['unread_reactions'] as List?)?.isNotEmpty == true) {
            reported.remove(mid);
            visitedReactions.remove(mid);
            checkViews();
          }
        case 'updateMessageIsPinned':
          meta();
        case 'updateMessageInteractionInfo':
          messages[u['message_id']]?['interaction_info'] =
              u['interaction_info'];
        case 'updateMessageEdited':
          if (u.containsKey('reply_markup')) {
            messages[u['message_id']]?['reply_markup'] = u['reply_markup'];
          }
          messages[u['message_id']]?['edit_date'] = u['edit_date'];
        case 'updateMessageContent':
          noteTranslations.removeWhere((k, v) => k.$1 == u['message_id']);
          translations.remove(u['message_id']);
          attempted.remove(u['message_id']);
          if (hiddenMembership(u['new_content'], messages[u['message_id']]?['sender_id'])) {
            messages.remove(u['message_id']);
            buffered.remove(u['message_id']);
            picked.remove(u['message_id']);
          } else {
            messages[u['message_id']]?['content'] = u['new_content'];
          }
        default:
          return;
      }
      setState(() {});
      translate();
    });
    load();
  }

  int get mentionCount =>
      (widget.session.chats[id] ?? widget.chat)['unread_mention_count']
          as int? ??
      0;
  Future<void> refreshHearts() async {
    final s = widget.session;
    final rev = s.reactionRevision[id];
    try {
      final data = await api
          .call('getChat', {'chat_id': id})
          .timeout(const Duration(seconds: 8));
      if (!mounted ||
          data['id'] != id ||
          data['unread_reaction_count'] is! int ||
          s.reactionRevision[id] != rev) {
        return;
      }
      s.update({
        '@type': 'updateChatUnreadReactionCount',
        'chat_id': id,
        'unread_reaction_count': data['unread_reaction_count'],
      });
    } catch (_) {
      /* Live TDLib updates remain authoritative. */
    }
  }

  int get heartCount =>
      widget.session.reactionTotals[id] ??
      (widget.session.chats[id] ?? widget.chat)['unread_reaction_count']
          as int? ??
      0;
  bool clearingMentions = false;
  Future<void> clearMentions({bool heart = false}) async {
    if (clearingMentions ||
        resolvingMention ||
        (heart ? heartCount : mentionCount) == 0) {
      return;
    }
    clearingMentions = true;
    try {
      await api
          .call(heart ? 'readAllChatReactions' : 'readAllChatMentions', {
            'chat_id': id,
          })
          .timeout(const Duration(seconds: 15));
      (heart ? visitedReactions : visitedMentions).clear();
      // TDLib updates unread_mention_count; never advance the inbox cursor.
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                heart
                    ? 'Reaktionen konnten nicht als gelesen markiert werden'
                    : 'Erwähnungen konnten nicht als gelesen markiert werden',
                heart
                    ? 'Could not mark reactions as read'
                    : 'Could not mark mentions as read',
              ),
            ),
          ),
        );
      }
    } finally {
      clearingMentions = false;
    }
  }

  int? mentionTarget;
  bool resolvingMention = false;
  final visitedMentions = <int>{};
  final visitedReactions = <int>{};
  bool targetIsReaction = false;
  Future<void> nextMention({bool heart = false}) async {
    if (clearingMentions || resolvingMention || locating || initialJump) return;
    targetIsReaction = heart;
    final visited = heart ? visitedReactions : visitedMentions;
    setState(() => resolvingMention = true);
    try {
      // Ask TDLib for actual pending mentions, not username matches. Never
      // insert search results into the history or mark a result read here.
      final cursors = <int>{};
      int cursor = 0;
      int? first;
      while (mounted && cursors.add(cursor)) {
        final page = await api
            .call('searchChatMessages', {
              'chat_id': id,
              'query': '',
              'from_message_id': cursor,
              'offset': 0,
              'limit': 50,
              'filter': {
                '@type': heart
                    ? 'searchMessagesFilterUnreadReaction'
                    : 'searchMessagesFilterUnreadMention',
              },
            })
            .timeout(const Duration(seconds: 12));
        if (!mounted) return;
        for (final row in (page['messages'] as List).whereType<Json>()) {
          final mid = row['id'];
          if (mid is! int ||
              mid <= 0 ||
              row['chat_id'] != id ||
              removed.contains(mid) ||
              (heart
                  ? row['is_outgoing'] != true ||
                        (row['unread_reactions'] as List?)?.isEmpty == true
                  : row['contains_unread_mention'] == false)) {
            continue;
          }
          first ??= mid;
          if (!visited.contains(mid)) {
            if (heart) {
              reported.remove(mid);
              messages[mid]?['unread_reactions'] = row['unread_reactions'];
            }
            mentionTarget = mid;
            findOriginal(mid, glow: false);
            return;
          }
        }
        cursor = page['next_from_message_id'] ?? 0;
        if (cursor == 0) break;
      }
      if (!mounted) return;
      if (first != null) {
        visited.clear();
        mentionTarget = first;
        findOriginal(first, glow: false);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                heart
                    ? 'Keine ungelesene Reaktion gefunden'
                    : 'Keine ungelesene Erwähnung gefunden',
                heart ? 'No unread reaction found' : 'No unread mention found',
              ),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                heart
                    ? 'Reaktionen konnten nicht geladen werden'
                    : 'Erwähnungen konnten nicht geladen werden',
                heart ? 'Could not load reactions' : 'Could not load mentions',
              ),
            ),
            action: SnackBarAction(
              label: tr(context, 'Erneut versuchen', 'Retry'),
              onPressed: () => nextMention(heart: heart),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => resolvingMention = false);
        checkViews();
      }
    }
  }

  late final historyScroll = ScrollController(keepScrollOffset: !openAtLatest);
  final anchor = GlobalKey();
  // Linked messages start at Telegram's resolved message rather than walking
  // every history page from the latest message down to a remote target.
  int? newerCursor;
  bool loadingNewer = false, reloadHead = false, alignHead = false;
  Future<void> loadNewer() async {
    final from = newerCursor;
    if (from == null || loadingNewer) return;
    loadingNewer = true;
    try {
      final r = await api
          .call('getChatHistory', {
            'chat_id': id,
            'from_message_id': from,
            'offset': -49,
            'limit': 50,
            'only_local': false,
          })
          .timeout(const Duration(seconds: 15));
      if (!mounted || newerCursor != from) return;
      final rows = (r['messages'] as List)
          .whereType<Json>()
          .where(
            (m) =>
                m['chat_id'] == id &&
                m['id'] is int &&
                m['id'] > from &&
                m['content'] is Json,
          )
          .toList();
      final last =
          (widget.session.chats[id] ?? widget.chat)['last_message']?['id'];
      if (rows.isEmpty && last is int && last > from) return;
      setState(() {
        for (final m in rows) {
          if (!removed.contains(m['id']) && !hiddenMembership(m['content'], m['sender_id'])) {
            messages.putIfAbsent(m['id'], () => m);
            buffered.remove(m['id']);
          }
        }
        final next = rows.isEmpty
            ? null
            : rows.map<int>((m) => m['id']).reduce(math.max);
        newerCursor = last != null && last == next ? null : next;
        if (newerCursor == null &&
            historyScroll.hasClients &&
            historyScroll.position.extentBefore <= .5) {
          showLatest = false;
          buffered.clear();
        }
      });
      translate();
    } catch (_) {
      // Keep the boundary for the next scroll. The latest button remains usable.
    } finally {
      loadingNewer = false;
    }
  }

  int? jumpTarget;
  final buffered = <int>{};
  bool showLatest = false;
  bool draggingHistory = false;

  void updateLatestButton({bool target = false}) {
    if (!mounted || !historyScroll.hasClients ||
        !historyScroll.position.hasContentDimensions) {
      return;
    }
    final distance = historyScroll.position.extentBefore;
    // Only a drag towards history or a deliberate message target can leave the end.
    final away = newerCursor != null ||
        (distance > (showLatest ? .5 : 8) &&
            (showLatest || target || !openAtLatest));
    if (showLatest == away) return;
    setState(() {
      showLatest = away;
      if (!away) buffered.clear();
    });
  }

  void followNewHead() {
    if (showLatest || draggingHistory || locating || initialJump || newerCursor != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || showLatest || draggingHistory || locating || initialJump ||
          newerCursor != null || !historyScroll.hasClients) { return; }
      final pos = historyScroll.position;
      if (pos.hasContentDimensions && pos.extentBefore > .5) {
        historyScroll.jumpTo(pos.minScrollExtent);
      }
    });
  }

  final pulseBounds = GlobalKey();
  int? pulseTarget;
  bool pulsePending = false;
  AnimationController? pulse;

  void preparePulse(int? mid) {
    pulse?.reset();
    pulseTarget = mid;
    pulsePending = false;
    if (mid != null) {
      pulse ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2700),
      );
    }
  }

  void startVisiblePulse() {
    if (!pulsePending || pulseTarget == null || pulseTarget != jumpTarget ||
        locating || initialJump || opening?.isCompleted == false ||
        ModalRoute.of(context)?.isCurrent != true ||
        (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) !=
            AppLifecycleState.resumed) {return;}
    final view = viewport.currentContext?.findRenderObject();
    final frame = pulseBounds.currentContext?.findRenderObject();
    if (view is! RenderBox || !view.attached || !view.hasSize ||
        frame is! RenderBox || !frame.attached || !frame.hasSize) {return;}
    final area = view.localToGlobal(Offset.zero) & view.size;
    final bounds = frame.localToGlobal(Offset.zero) & frame.size;
    final visible = area.intersect(bounds);
    if (visible.isEmpty || visible.height < math.min(area.height, bounds.height) * .5) return;
    pulsePending = false;
    pulse!.forward(from: 0);
  }

  int? flash;
  Timer? flashEnd;
  void latest() {
    if (!mounted) return;
    if (newerCursor != null) {
      newerCursor = null;
      alignHead = true;
      historyCursor = 0;
      historyLoaded = false;
      done = false;
      messages.removeWhere(
        (k, v) => !buffered.contains(k) && v['sending_state'] == null,
      );
      if (busy) {
        reloadHead = true;
      } else {
        load();
      }
    }
    setState(() {
      unreadBoundary = null;
      buffered.clear();
      showLatest = false;
      draggingHistory = false;
      initialJump = false;
      locating = false;
      preparePulse(null);
      jumpTarget = null;
    });
    if (historyScroll.hasClients &&
        historyScroll.position.hasContentDimensions) {
      historyScroll.jumpTo(0);
    }
  }

  void unavailable() {
    setState(() {
      locating = false;
      initialJump = false;
      preparePulse(null);
      jumpTarget = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tr(
            context,
            'Originalnachricht nicht verfügbar',
            'Original message unavailable',
          ),
        ),
      ),
    );
  }

  void findOriginal(int mid, {bool glow = true}) {
    if (removed.contains(mid)) {
      unavailable();
      return;
    }
    setState(() {
      unreadBoundary = null;
      preparePulse(glow ? mid : null);
      jumpTarget = mid;
      locating = true;
      initialJump = false;
      buffered.clear();
    });
    scheduleFill();
  }

  int? unreadBoundary, firstUnread;
  bool locating = false, initialJump = false;
  bool pendingFill = false;
  void scheduleFill() {
    if (pendingFill || !mounted) return;
    pendingFill = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      pendingFill = false;
      fill();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void fill() {
    if (!mounted || !historyScroll.hasClients || failedLoad || busy) {
      return;
    }
    final pos = historyScroll.position;
    if (!pos.hasContentDimensions) {
      return;
    }
    if (locating) {
      final mid = jumpTarget;
      if (messages.containsKey(mid)) {
        locating = false;
        initialJump = true;
        if (anchor.currentContext == null && pos.pixels > 0) {
          historyScroll.jumpTo(0);
          scheduleFill();
          return;
        }
      } else if (done ||
          (historyLoaded && messages.keys.any((v) => v < mid!))) {
        unavailable();
        checkViews();
        return;
      }
    }
    if (initialJump) {
      final current = anchor.currentContext;
      if (current != null) {
        initialJump = false;
        Scrollable.ensureVisible(current, alignment: .5);
        updateLatestButton(target: true);
        if (jumpTarget != null && mentionTarget == jumpTarget) {
          (targetIsReaction ? visitedReactions : visitedMentions).add(
            jumpTarget!,
          );
          mentionTarget = null;
        }
        flashEnd?.cancel();
        if (pulseTarget != null && pulseTarget == jumpTarget) {
          flash = null;
          pulsePending = true;
          WidgetsBinding.instance.ensureVisualUpdate();
        } else {
          setState(() => flash = jumpTarget);
          flashEnd = Timer(const Duration(milliseconds: 1300), () {
            if (mounted) setState(() => flash = null);
          });
        }
        checkViews();
        // A notification can initially yield only its own cached message.
        // No scroll event will follow when that page fits the viewport.
        if (widget.fromAlert) scheduleFill();
        return;
      }
      if (pos.extentAfter > 0) {
        historyScroll.jumpTo(
          math.min(
            pos.maxScrollExtent,
            pos.pixels + pos.viewportDimension * .75,
          ),
        );
        scheduleFill();
        return;
      }
      unavailable();
    }
    if (!done &&
        (messages.length < 50 ||
            unreadBoundary != null ||
            locating ||
            pos.extentAfter < 180)) {
      load();
    }
  }

  // Advance only through contiguous history pages. Live events, temporary
  // outgoing IDs and deletions must never move the pagination boundary.
  int historyCursor = 0;
  bool historyLoaded = false;
  Timer? warming;
  int warmAttempts = 0;
  bool failedLoad = false;
  bool opened = false;
  void load() => run(() async {
    failedLoad = false;
    try {
      final cursor = historyCursor;
      if (!opened) {
        await api
            .call('openChat', {'chat_id': id})
            .timeout(const Duration(seconds: 15));
        if (!mounted) {
          return;
        }
        opened = true;
      }
      Future<List> page(int from, {int offset = 0, int limit = 50}) async {
        final result = await api
            .call('getChatHistory', {
              'chat_id': id,
              'from_message_id': from,
              'offset': offset,
              'limit': limit,
              'only_local': false,
            })
            .timeout(const Duration(seconds: 15));
        final list = result['messages'] as List;
        widget.session.notePeople(
          id,
          list.map((m) => m['sender_id']?['user_id']),
        );
        return list;
      }

      final hit = widget.linkedMessage;
      final linked =
          cursor == 0 && hit != null && jumpTarget == hit['id'] && locating;
      final start = unreadBoundary;
      List rows = const [];
      var aroundUnread = false;
      if (cursor == 0 && start != null && start > 0 && isGroupRoom &&
          ((widget.session.chats[id] ?? widget.chat)['unread_count'] ?? 0) > 50) {
        final around = await page(start, offset: -30);
        if (!mounted) return;
        if (unreadBoundary == start && around.any((m) => m['id'] == start) &&
            around.any((m) => m['id'] > start && m['is_outgoing'] != true &&
                !hiddenMembership(m['content'], m['sender_id']))) {
          rows = around;
          aroundUnread = true;
        }
      }
      if (!aroundUnread) {
        rows = linked ? await page(hit['id'], offset: -20) : await page(cursor);
      }
      if (cursor != 0 && historyCursor != cursor) return;
      if (linked && locating && !removed.contains(hit['id'])) {
        rows = [...rows, hit];
      }
      if (!mounted) return;
      bool valid(dynamic m) =>
          m is Json &&
          (m['chat_id'] == null || m['chat_id'] == id) &&
          m['date'] is int &&
          m['content'] is Json &&
          m['id'] is int &&
          m['id'] > 0;
      bool advances(dynamic m) => valid(m) && (cursor == 0 || m['id'] < cursor);
      // TDLib may return only the inclusive boundary while filling its cache.
      if (!rows.any(advances)) {
        rows = await page(cursor, limit: 100);
        if (!mounted) return;
      }
      if (widget.fromAlert) {
        final target = widget.highlight!;
        if (cursor == 0 &&
            !rows.any((m) => m is Json && m['id'] is int && m['id'] > target)) {
          // A stale local head may precede the notification. Prefer a single
          // contiguous window instead of stitching unrelated pages together.
          final around = await page(target, offset: -20);
          if (!mounted) return;
          if (around.any((m) => m is Json && m['id'] == target)) {
            final latest = await page(0);
            if (!mounted) return;
            final ids = around.whereType<Json>().map((m) => m['id']).toSet();
            if (latest.whereType<Json>().any((m) => ids.contains(m['id']))) {
              rows = [...latest, ...around];
            } else if (latest.whereType<Json>().any((m) => m['id'] > target)) {
              rows = latest;
            } else {
              rows = around;
            }
          }
        }
      }
      if ((linked && locating || aroundUnread) && rows.any(valid)) {
        final top = rows.where(valid).map<int>((m) => m['id']).reduce(math.max);
        final last =
            (widget.session.chats[id] ?? widget.chat)['last_message']?['id'];
        if (last == null || top < last) {
          newerCursor = top;
          showLatest = true;
        }
      }
      if (reloadHead) return;
      final pageIds = rows.where(advances).map<int>((m) => m['id']).toList();
      if (rows.isNotEmpty && !rows.any(valid)) {
        throw StateError('Invalid history');
      }
      done = pageIds.isEmpty;
      if (done && messages.length < 50 && warmAttempts < 3) {
        warming?.cancel();
        warming = Timer(
          Duration(milliseconds: [150, 450, 1000][warmAttempts++]),
          () {
            if (!mounted || historyCursor != cursor) return;
            done = false;
            if (!busy) {
              load();
            }
          },
        );
      }
      if (!done) historyCursor = pageIds.reduce(math.min);
      for (final m in rows.where(valid)) {
        if (!removed.contains(m['id']) && !hiddenMembership(m['content'], m['sender_id'])) {
          messages.putIfAbsent(m['id'], () => m);
        }
      }
      historyLoaded = true;
      if (alignHead && cursor == 0) {
        alignHead = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              historyScroll.hasClients &&
              !locating &&
              !initialJump &&
              historyScroll.position.pixels != 0) {
            historyScroll.jumpTo(0);
          }
        });
      }
      final boundary = unreadBoundary;
      if (boundary != null &&
          (done || messages.keys.any((mid) => mid <= boundary))) {
        unreadBoundary = null;
        final candidates = messages.keys.where(
          (mid) =>
              mid > boundary &&
              messages[mid]?['is_outgoing'] != true &&
              !buffered.contains(mid),
        );
        if (candidates.isNotEmpty) {
          firstUnread = jumpTarget = candidates.reduce(math.min);
          locating = true;
        }
      }
      scheduleFill();
    } catch (_) {
      failedLoad = true;
      rethrow;
    }
    translate();
  });
  @override
  void dispose() {
    timer?.cancel();
    if (timer != null && widget.session.ready) saveDraft();
    if (widget.session.outbox.editors[id] == settleText) {
      widget.session.outbox.editors.remove(id);
    }
    WidgetsBinding.instance.removeObserver(this);
    _keyboardOverlay?.roomVisibility(this, false);
    opening?.removeStatusListener(routeChanged);
    retryRead?.cancel();
    flashEnd?.cancel();
    pulse?.dispose();
    warming?.cancel();
    historyScroll.dispose();
    sub.cancel();
    input.dispose();
    widget.session.dispatch({'@type': 'closeChat', 'chat_id': id});
    super.dispose();
  }

  void send([String? suggestion]) => run(() async {
    final text = input.text;
    if (text.trim().isEmpty) return;
    timer?.cancel();
    if (editing case final int mid) {
      final edited = await api.call('editMessageText', {
        'chat_id': id,
        'message_id': mid,
        'input_message_content': {
          '@type': 'inputMessageText',
          'text': {
            '@type': 'formattedText',
            'text': text,
            'entities': input.entities,
          },
        },
      });
      if (!mounted || editing != mid) return;
      if (edited['id'] == mid &&
          edited['content'] is Json &&
          !removed.contains(mid)) {
        messages[mid] = edited;
      }
      stopEdit();
      return;
    }
    final m = await widget.session.outbox.submit(
      widget.chat,
      text,
      suggestion ?? text,
      reply,
      entities: suggestion == null ? input.entities : [],
      topic: messages[reply]?['topic_id'],
    );
    if (!mounted || m == null) return;
    if (!removed.contains(m['id'])) messages[m['id']] = m;
    latest();
    reply = null;
  });
  @override
  Widget build(BuildContext c) {
    checkViews();
    final effective = widget.session.effectiveChat(widget.chat, writingRole);
    final canWrite =
        effective['permissions']['can_send_basic_messages'] == true;
    final snapshot = Map<int, Json>.of(messages);
    final keys = snapshot.keys.where((v) => !buffered.contains(v)).toList()
      ..sort((a, b) => b.compareTo(a));
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: picked.isNotEmpty
          ? AppBar(
              leadingWidth: 112,
              leading: Row(
                children: [
                  backControl(c),
                  IconButton(
                    onPressed: () => setState(picked.clear),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              title: Text('${picked.length}'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => run(() async {
                    final selection = [
                      for (final mid in picked)
                        if (messages[mid] != null) messages[mid]!,
                    ];
                    await removeMessages(
                      context,
                      widget.session,
                      widget.chat,
                      selection,
                    );
                  }),
                ),
                if (!contentLocked)
                  IconButton(
                    onPressed: () => run(() => forward(picked.toList())),
                    icon: const Icon(Icons.forward),
                  ),
                if (!contentLocked)
                  IconButton(
                    onPressed: () =>
                        run(() => forward(picked.toList(), copy: true)),
                    icon: const Icon(Icons.copy),
                  ),
              ],
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            if (picked.isEmpty)
              ListenableBuilder(
                listenable: widget.session,
                builder: (c, _) => fixedControls(c, header(c)),
              ),
            if (approveRequests && picked.isEmpty)
              JoinRequestBar(
                widget.session,
                id,
                key: ValueKey(('pending', id)),
              ),
            if (busy && keys.isEmpty) const LinearProgressIndicator(),
            if (failedLoad)
              ListTile(
                title: Text(
                  tr(
                    c,
                    'Verlauf konnte nicht geladen werden',
                    'Unable to load history',
                  ),
                ),
                trailing: TextButton(
                  onPressed: busy ? null : load,
                  child: Text(tr(c, 'Erneut versuchen', 'Retry')),
                ),
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (c, b) => Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      excludeFromSemantics: true,
                      onTap: () {
                        final focus = FocusManager.instance.primaryFocus;
                        final field = focus?.context
                            ?.findAncestorWidgetOfExactType<EditableText>();
                        if (field?.controller == input) focus?.unfocus();
                      },
                      child: NotificationListener<Notification>(
                      onNotification: (n) {
                        if (n is ScrollMetricsNotification && n.depth == 0 &&
                            showLatest && n.metrics.extentBefore <= .5) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            updateLatestButton();
                          });
                        }
                        if (n is! ScrollNotification || n.depth != 0) return false;
                        if (n is ScrollUpdateNotification && draggingHistory &&
                            n.dragDetails != null && (n.scrollDelta ?? 0) > 0) {
                          updateLatestButton(target: true);
                        }
                        if (n is ScrollEndNotification) {
                          draggingHistory = false;
                          followNewHead();
                        }
                        if (n is ScrollStartNotification && n.dragDetails != null) {
                          draggingHistory = true;
                          if (done &&
                              n.metrics.extentAfter < 180 &&
                              !busy &&
                              !failedLoad) {
                            done = false;
                            scheduleFill();
                          }
                          unreadBoundary = null;
                          initialJump = false;
                          locating = false;
                        }
                        return false;
                      },
                      child: ListView.builder(
                        key: viewport,
                        controller: historyScroll,
                        reverse: true,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        itemCount: keys.length + 1,
                        itemBuilder: (_, i) {
                          if (i == keys.length) {
                            if (failedLoad || busy) {
                              return const SizedBox.shrink();
                            }
                            return done
                                ? (keys.isEmpty
                                      ? Center(
                                          child: Text(
                                            tr(
                                              c,
                                              'Noch keine Nachrichten',
                                              'No messages yet',
                                            ),
                                          ),
                                        )
                                      : const SizedBox.shrink())
                                : const SizedBox.shrink();
                          }
                          final m = snapshot[keys[i]]!;
                          final stamp = day(c, m['date']);
                          return Column(
                            key: jumpTarget == m['id']
                                ? anchor
                                : ValueKey(m['id']),
                            children: [
                              if (i == keys.length - 1 ||
                                  stamp !=
                                      day(c, snapshot[keys[i + 1]]!['date']))
                                Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Glass(
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 3,
                                      ),
                                      child: Text(
                                        stamp,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                ),
                              if (firstUnread == m['id'])
                                Row(children: [
                                  const Expanded(child: Divider()),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    child: Text(tr(c, 'Ungelesene Nachrichten', 'Unread messages'),
                                        style: TextStyle(color: Theme.of(c).colorScheme.primary,
                                            fontWeight: FontWeight.bold)),
                                  ),
                                  const Expanded(child: Divider()),
                                ]),
                              if (isGroupRoom && const {
                                'messageChatAddMembers',
                                'messageChatDeleteMember',
                              }.contains(m['content']?['@type']))
                                memberNotice(m)
                              else
                              ReplyDrag(
                                onBack: picked.isEmpty
                                    ? () => Navigator.maybePop(c)
                                    : null,
                                onReply:
                                    picked.isEmpty &&
                                        m['sending_state'] == null &&
                                        canWrite
                                    ? () => startReply(m)
                                    : null,
                                child: GestureDetector(
                                  key:
                                      m['is_outgoing'] == true &&
                                              (m['unread_reactions'] as List?)
                                                      ?.isNotEmpty !=
                                                  true ||
                                          m['sending_state'] != null
                                      ? null
                                      : visibleRows.putIfAbsent(
                                          m['id'],
                                          () => GlobalKey(),
                                        ),
                                  onLongPressStart: (d) =>
                                      run(() => menu(m, d.globalPosition)),
                                  onDoubleTap:
                                      picked.isEmpty &&
                                          m['content']?['@type'] !=
                                              'messagePinMessage'
                                      ? () => run(
                                          () => react(
                                            m,
                                            widget
                                                    .session
                                                    .preferences
                                                    .options['reaction'] ??
                                                '👍',
                                          ),
                                        )
                                      : null,
                                  behavior: timedMedia(m) ? HitTestBehavior.opaque : null,
                                  onTap: picked.isEmpty
                                      ? timedMedia(m) ? () async {
                                          await openTimed(c, widget.session, m);
                                          if (mounted) setState(() {});
                                        } : null
                                      : () => setState(() {
                                          if (!picked.remove(m['id'])) {
                                            picked.add(m['id']);
                                          }
                                        }),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    color: flash == m['id']
                                        ? Theme.of(c).colorScheme.primary
                                              .withValues(alpha: .28)
                                        : Colors.transparent,
                                    child: ListenableBuilder(
                                      listenable: widget.session,
                                      builder: (ctx, _) => MessageRow(
                                        widget.session,
                                        m,
                                        content(c, m),
                                        frameKey: pulseTarget == m['id'] ? pulseBounds : null,
                                        jumpProgress: pulseTarget == m['id'] ? pulse : null,
                                        onOriginal: findOriginal,
                                        mediaHeight: b.maxHeight * .35,
                                        onPhoto: () => openPhotos(m),
                                        selected: picked.contains(m['id']),
                                        showSender:
                                            widget.chat['type']['user_id'] ==
                                            null,
                                        reactions: reactionStrip(c, m),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (i == 0)
                                ListenableBuilder(
                                  listenable: widget.session,
                                  builder: (_, _) => SizedBox(
                                    height:
                                        (mentionCount > 0 ? 58.0 : 0.0) +
                                        (heartCount > 0 ? 52 : 0),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    )),
                    Positioned(
                      right: 10,
                      bottom: 12,
                      child: ListenableBuilder(
                        listenable: widget.session,
                        builder: (c, _) {
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final heart in [true, false])
                                if ((heart ? heartCount : mentionCount) > 0)
                                  Padding(
                                    padding: EdgeInsets.only(
                                      bottom: heart && mentionCount > 0 ? 8 : 0,
                                    ),
                                    child: MentionButton(
                                      key: ValueKey(
                                        heart ? 'room-heart' : 'room-mention',
                                      ),
                                      heart: heart,
                                      count: heart ? heartCount : mentionCount,
                                      onLongPress: () =>
                                          clearMentions(heart: heart),
                                      onTap:
                                          resolvingMention ||
                                              locating ||
                                              initialJump
                                          ? null
                                          : () => nextMention(heart: heart),
                                    ),
                                  ),
                            ],
                          );
                        },
                      ),
                    ),
                    if (!failedLoad &&
                        (unreadBoundary != null ||
                            locating ||
                            initialJump ||
                            resolvingMention))
                      const Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: LinearProgressIndicator(),
                      ),
                  ],
                ),
              ),
            ),
            // Reserve a separate strip, so even right-aligned timestamps
            // remain outside the button throughout the transition.
            if (showLatest && MediaQuery.viewInsetsOf(c).bottom == 0)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 155),
                curve: Curves.easeOutCubic,
                builder: (_, value, child) => value == 0
                    ? const SizedBox.shrink()
                    : ClipRect(
                        child: Align(
                          alignment: Alignment.centerRight,
                          heightFactor: value,
                          child: IgnorePointer(
                            ignoring: value < .8,
                            child: Opacity(opacity: value, child: child),
                          ),
                        ),
                      ),
                child: Padding(
                  padding: const EdgeInsets.only(right: 10, top: 2, bottom: 2),
                  child: Badge.count(
                    count: buffered.length,
                    isLabelVisible: buffered.isNotEmpty,
                    child: IconButton(
                      style: IconButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size.square(36),
                        fixedSize: const Size.square(36),
                        tapTargetSize: MaterialTapTargetSize.padded,
                      ),
                      tooltip: tr(c, 'Neueste Nachricht', 'Latest message'),
                      onPressed: latest,
                      icon: const Icon(Icons.arrow_downward, size: 19),
                    ),
                  ),
                ),
              ),
            if (editing != null)
              Glass(
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.edit),
                  title: Text(tr(c, 'Bearbeiten', 'Edit')),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: busy ? null : () => setState(stopEdit),
                  ),
                ),
              )
            else if (messages[reply] case final original?)
              ReplyPreview(
                widget.session,
                original,
                () => setState(() {
                  replyGeneration++;
                  reply = null;
                }),
              ),
            if (error != null && !failedLoad)
              Text(error!, maxLines: 2, overflow: TextOverflow.ellipsis),
            if (canWrite)
              Composer(
                widget.session,
                effective,
                input,
                send,
                busy,
                reply,
                (sent) {
                  if (mounted) {
                    setState(() {
                      if (sent['chat_id'] == id &&
                          sent['id'] is int &&
                          sent['content'] is Json &&
                          !removed.contains(sent['id'])) {
                        messages[sent['id']] = sent;
                        latest();
                      }
                      reply = null;
                    });
                  }
                },
                suggest: send,
                editing: editing != null,
                topic: messages[reply]?['topic_id'],
              ),
          ],
        ),
      ),
    );
  }
}

class MemberSearch extends StatefulWidget {
  final Session session;
  final int group;
  final int? initial;
  const MemberSearch(this.session, this.group, {this.initial, super.key});
  @override
  State<MemberSearch> createState() => _MemberSearch();
}

class _MemberSearch extends State<MemberSearch> {
  @override
  void initState() {
    super.initState();
    if (widget.initial != null) {
      fetch(widget.initial.toString(), 0);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) pick();
      });
    }
  }

  Future<void> pick() async {
    final result = await people(
      context,
      widget.session,
      tr(context, 'Benutzernachrichten', 'View User Messages'),
      group: widget.group,
      members: true,
      single: true,
    );
    if (!mounted) return;
    if (result != null) {
      await fetch(result.first.toString(), 0);
    } else if (query.isEmpty) {
      Navigator.maybePop(context);
    }
  }

  final items = <Json>[];
  String query = '';
  int next = 0;
  bool loading = false;
  String? error;
  Future<void> fetch(String value, int cursor) async {
    if (loading || value.trim().isEmpty) return;
    setState(() {
      loading = true;
      error = null;
      if (cursor == 0) {
        items.clear();
        query = value;
        next = 0;
      }
    });
    try {
      final page = await widget.session.api.memberMessages(
        widget.group,
        query,
        cursor: cursor,
      );
      final seen = items.map((m) => m['id']).toSet();
      items.addAll(
        (page['messages'] as List).whereType<Json>().where(
          (m) => m['chat_id'] == widget.group && seen.add(m['id']),
        ),
      );
      next = page['next_from_message_id'] ?? 0;
      if (next == cursor) next = 0;
    } catch (e) {
      error = e.toString();
    }
    if (mounted) {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(tr(c, 'Benutzernachrichten', 'View User Messages')),
    ),
    body: SafeArea(
      child: Column(
        children: [
          TextButton.icon(
            onPressed: loading ? null : pick,
            icon: const Icon(Icons.person_search),
            label: Text(
              query.isEmpty
                  ? tr(c, 'Mitglieder suchen', 'Search members')
                  : display(widget.session.users[int.tryParse(query)]),
            ),
          ),
          if (loading) const LinearProgressIndicator(),
          if (error != null) Text(error!),
          if (!loading && error == null && query.isNotEmpty && items.isEmpty)
            Text(tr(c, 'Keine Treffer', 'No matches')),
          Expanded(
            child: ListView.builder(
              itemCount: items.length,
              itemBuilder: (c, i) {
                final s = widget.session,
                    m = items[i],
                    chat = s.chats[widget.group];
                final formatted =
                    m['content']?['text'] ?? m['content']?['caption'];
                return InkWell(
                  onTap: chat == null
                      ? null
                      : () => Navigator.push(
                          c,
                          roomRoute(s, chat, highlight: m['id']),
                        ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    child: Column(
                      children: [
                        if (i == 0 ||
                            day(c, m['date']) != day(c, items[i - 1]['date']))
                          Text(day(c, m['date'])),
                        MessageRow(
                          s,
                          m,
                          formatted is Json
                              ? RichMessage(formatted, session: s)
                              : Text(summary(m)),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (next != 0)
            TextButton(
              onPressed: loading ? null : () => fetch(query, next),
              child: Text(tr(c, 'Weitere Treffer', 'More results')),
            ),
        ],
      ),
    ),
  );
}

class _ReactionSenders extends StatefulWidget {
  final Session session;
  final Json message, reaction;
  final bool allowed;
  final Widget Function(List) builder;
  const _ReactionSenders({super.key, required this.session, required this.message,
    required this.reaction, required this.allowed, required this.builder});
  @override
  State<_ReactionSenders> createState() => _ReactionSendersState();
}

class _ReactionSendersState extends State<_ReactionSenders> {
  late List senders = widget.reaction['recent_sender_ids'] ?? const [];
  @override
  void initState() {
    super.initState();
    final count = widget.reaction['total_count'];
    final own = widget.reaction['used_sender_id'];
    if (widget.reaction['is_chosen'] == true && own is Json &&
        own['user_id'] is int && count is int && count <= 3 &&
        senders.length < count &&
        !senders.any((sender) => sender['user_id'] == own['user_id'])) {
      senders = [...senders, own];
    }
    if (widget.allowed && count is int && count > 0 && count <= 3 &&
        senders.length < count) {
      load(count);
    }
  }

  Future<void> load(int count) async {
    try {
      final result = await widget.session.api.call('getMessageAddedReactions', {
        'chat_id': widget.message['chat_id'],
        'message_id': widget.message['id'],
        'reaction_type': widget.reaction['type'],
        'offset': '',
        'limit': 3,
      }).timeout(const Duration(seconds: 6));
      final people = (result['reactions'] as List).whereType<Json>()
          .map((r) => r['sender_id']).whereType<Json>().toList();
      if (mounted && people.length == count && result['total_count'] == count) {
        setState(() => senders = people);
      }
    } catch (_) {
      // Retain Telegram's count when the sender list isn't available.
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(senders);
}

class MessageReactionLabel extends StatelessWidget {
  final String emoji;
  final int count;
  final Widget? sticker;
  final bool chosen;
  final Session? session;
  final List senders;
  const MessageReactionLabel(
    this.emoji,
    this.count, {
    super.key,
    this.sticker,
    this.chosen = false,
    this.session,
    this.senders = const [],
  });

  // Only identities explicitly included with this reaction, never inferred
  // from chat membership or from the current participant.
  bool get _showPeople =>
      count >= 1 &&
      count <= 3 &&
      senders.length == count &&
      senders.every(
        (sender) =>
            sender is Json &&
            (sender['user_id'] is int || sender['chat_id'] is int),
      );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tint = chosen ? colors.primary : colors.onSurface;
    final number = Text(
      '$count',
      style: TextStyle(
        fontSize: 14,
        fontWeight: chosen ? FontWeight.w900 : FontWeight.w600,
        color: chosen
            ? colors.primary
            : DefaultTextStyle.of(context).style.color ?? colors.onSurface,
      ),
    );
    final s = session;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            tint.withValues(alpha: chosen ? .26 : .11),
            tint.withValues(alpha: chosen ? .15 : .05),
          ],
        ),
        border: chosen ? Border.all(color: tint.withValues(alpha: .65)) : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            sticker ?? Text(emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 4),
            if (s == null || !_showPeople)
              number
            else
              SizedBox(
                width: 16 + 10.0 * (count - 1),
                height: 16,
                child: Stack(
                  children: [
                    for (var i = 0; i < count; i++)
                      Positioned(
                        left: i * 10.0,
                        child: _ReactionAvatar(s, senders[i], i < count - 1),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReactionAvatar extends StatefulWidget {
  final Session session;
  final Json sender;
  final bool overlapped;
  _ReactionAvatar(this.session, this.sender, this.overlapped)
    : super(key: ValueKey((session, sender['user_id'], sender['chat_id'])));

  @override
  State<_ReactionAvatar> createState() => _ReactionAvatarState();
}

class _ReactionAvatarState extends State<_ReactionAvatar> {
  // Coalesce lookups across emoji chips, never share results across accounts.
  static final _pending = <(Session, int), Future<Json>>{};
  late final int? uid = widget.sender['user_id'];
  late final Json? initial = widget.session.fullUsers[uid];
  late final Future<Json>? info = _lookup();

  Future<Json>? _lookup() {
    final s = widget.session, id = uid;
    if (id == null || id <= 0 || initial?['public_photo'] != null) return null;
    final key = (s, id);
    return _pending.putIfAbsent(
      key,
      () => Future<Json>.sync(() => s.api.call('getUserFullInfo', {'user_id': id}))
          .timeout(const Duration(seconds: 6))
          .whenComplete(() {
            _pending.remove(key);
          }),
    );
  }

  String? photoId;
  Future<String>? path;

  Future<String> publicImage(List<Json> files) async {
    for (final file in files) {
      try {
        final image = await widget.session.download(file);
        if (image.isNotEmpty && File(image).existsSync()) return image;
      } catch (_) {
        // Another size of the same public photo may still be available.
      }
    }
    throw StateError('Public image unavailable');
  }

  @override
  Widget build(BuildContext context) => ClipOval(
    child: SizedBox.square(
      dimension: 16,
      child: FutureBuilder<Json>(
        future: info,
        builder: (context, snapshot) => ListenableBuilder(
          listenable: widget.session,
          builder: (context, _) {
            final s = widget.session, colors = Theme.of(context).colorScheme;
            final peer = s.sender(widget.sender);
            final deleted = peer?['type']?['@type'] == 'userTypeDeleted';
            final names =
                [peer?['title'], peer?['first_name'], peer?['last_name']]
                    .whereType<String>()
                    .expand((v) => v.trim().split(RegExp(r'\s+')))
                    .where((v) => v.isNotEmpty);
            final initials = deleted
                ? ''
                : names
                      .take(2)
                      .map((v) => v.characters.first)
                      .join()
                      .toUpperCase();
            final neutral = ColoredBox(
              color: colors.surfaceContainerHighest,
              child: Center(
                child: initials.isEmpty
                    ? Icon(Icons.person, size: 11, color: colors.onSurface)
                    : Padding(
                        padding: widget.overlapped
                            ? const EdgeInsets.only(left: 1, right: 6)
                            : EdgeInsets.zero,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            initials,
                            style: TextStyle(
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                      ),
              ),
            );
            // Never use an address-book image or a cached thumbnail by itself.
            final cached = s.fullUsers[uid];
            final full = identical(cached, initial) ? snapshot.data ?? cached : cached;
            final avatar = peer?['profile_photo'];
            final main = full?['photo'];
            final verified = main is Json && main['id'] is int &&
                main['id'] != 0 && avatar?['id'] == main['id'] &&
                avatar?['is_personal'] != true && full?['personal_photo'] == null &&
                (identical(full, snapshot.data) || uid == s.me?['id']);
            final public = full?['public_photo'] ?? (verified ? main : null);
            final sizes = public?['sizes'];
            final files = <int, Json>{};
            void add(dynamic file) {
              if (file is Json && file['id'] is int && file['id'] > 0) {
                files[file['id']] = file;
              }
            }
            if (!deleted && uid != null && public is Json) {
              if (sizes is List) {
                for (final size in sizes.whereType<Json>()) {
                  add(size['photo']);
                }
              }
              if (public['id'] is int && public['id'] != 0 &&
                  avatar?['id'] == public['id'] && avatar?['is_personal'] != true) {
                add(avatar['small']);
              }
            }
            if (files.isEmpty) {
              photoId = null;
              path = null;
              return neutral;
            }
            final key = files.keys.join(',');
            if (photoId != key) {
              photoId = key;
              path = publicImage(files.values.toList());
            }
            return FutureBuilder<String>(
              key: ValueKey(photoId),
              future: path,
              builder: (context, image) => image.data == null
                  ? neutral
                  : Image.file(
                      File(image.data!),
                      width: 16,
                      height: 16,
                      fit: BoxFit.cover,
                      cacheWidth: (16 * MediaQuery.devicePixelRatioOf(context))
                          .ceil(),
                      errorBuilder: (_, _, _) => neutral,
                    ),
            );
          },
        ),
      ),
    ),
  );
}
