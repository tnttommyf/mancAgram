import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'session.dart';
import 'telegram.dart';

const statusPrivacy = 'userPrivacySettingShowStatus';
bool unrestricted(Json? ruleSet) {
  final rules = ruleSet?['rules'];
  return rules is List &&
      rules.length == 1 &&
      rules.first is Json &&
      rules.first['@type'] == 'userPrivacySettingRuleAllowAll';
}

// Never infer a viewer’s access from the timestamp on our own Telegram user.
class ProfilePresence extends StatefulWidget {
  final Session session;
  final int uid;
  const ProfilePresence(this.session, this.uid, {super.key});
  @override
  State<ProfilePresence> createState() => _Presence();
}

class _Presence extends State<ProfilePresence> with WidgetsBindingObserver {
  Json? person;
  bool show = false;
  int revision = 0, rights = 0;
  Timer? expiry;
  bool get own => widget.uid == widget.session.me?['id'];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.session.profileEvents.addListener(update);
    refresh();
  }

  @override
  void dispose() {
    widget.session.profileEvents.removeListener(update);
    WidgetsBinding.instance.removeObserver(this);
    expiry?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  void refresh() {
    expiry?.cancel();
    setState(() {
      person = null;
      show = false;
    });
    final r = ++revision;
    final p = ++rights;
    final api = widget.session.api;
    if (own) {
      api
          .call('getUserPrivacySettingRules', {
            'setting': {'@type': statusPrivacy},
          })
          .then((v) {
            if (mounted && p == rights) setState(() => show = unrestricted(v));
          }, onError: (Object _) {});
    }
    api.call('getUser', {'user_id': widget.uid}).then((v) {
      if (mounted && r == revision && v['id'] == widget.uid) accept(v);
    }, onError: (Object _) {});
  }

  void accept(Json u) {
    expiry?.cancel();
    final status = u['status'];
    if (status is Json &&
        status['@type'] != 'userStatusOffline' &&
        status.containsKey('was_online')) {
      u = {...u, 'status': Json.of(status)..remove('was_online')};
    }
    if (status?['@type'] == 'userStatusOnline' && status['expires'] is int) {
      final delay = DateTime.fromMillisecondsSinceEpoch(
        status['expires'] * 1000,
      ).difference(DateTime.now());
      if (delay <= Duration.zero) {
        setState(() => person = null);
        return;
      }
      expiry = Timer(delay, refresh);
    }
    setState(() => person = u);
  }

  void update() {
    final event = widget.session.profileEvents.value;
    if (event == null) return;
    if (event['@type'] == 'updateUserPrivacySettingRules' &&
        own &&
        event['setting']?['@type'] == statusPrivacy) {
      rights++;
      setState(() => show = unrestricted(event['rules']));
    } else if (event['@type'] == 'updateUserStatus' &&
        event['user_id'] == widget.uid) {
      revision++;
      accept({...?person, 'status': event['status']});
    } else if (event['@type'] == 'updateUser' &&
        event['user']?['id'] == widget.uid) {
      revision++;
      accept(event['user']);
    }
  }

  @override
  Widget build(BuildContext c) {
    final text = own && !show
        ? tr(c, 'Zuletzt online verborgen', 'Last seen hidden')
        : presence(c, person);
    return text.isEmpty
        ? const SizedBox.shrink()
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if ((!own || show) &&
                  person?['type']?['@type'] != 'userTypeBot' &&
                  person?['status']?['@type'] == 'userStatusOnline' &&
                  (person?['status']?['expires'] ?? 0) >
                      DateTime.now().millisecondsSinceEpoch ~/ 1000) ...[
                const Icon(Icons.circle, color: Colors.green, size: 11),
                const SizedBox(width: 5),
              ],
              if (own && !show) ...[
                Icon(
                  Icons.visibility_off_outlined,
                  size: 19,
                  color: Theme.of(c).colorScheme.primary,
                ),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(c).colorScheme.onSurface,
                    fontSize: 12,
                    shadows: [
                      Shadow(
                        color: Theme.of(c).colorScheme.surface,
                        blurRadius: 3,
                      ),
                    ],
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          );
  }
}
