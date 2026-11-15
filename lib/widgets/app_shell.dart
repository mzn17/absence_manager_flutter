import 'package:flutter/material.dart';

import '../core/utils.dart';
import '../models/people.dart';
import '../screens/shared/notifications_page.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import 'common.dart';

class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key, required this.profile});

  final AppProfile profile;

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final count = await NotificationService.unreadCount(widget.profile.id);
      if (mounted) setState(() => _count = count);
    } catch (_) {
      // Silencieux : la cloche ne doit pas bloquer l'écran.
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Notifications',
      onPressed: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => NotificationsPage(profile: widget.profile),
          ),
        );
        _load();
      },
      icon: Badge(
        isLabelVisible: _count > 0,
        label: Text(_count > 9 ? '9+' : '$_count'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}

class LogoutButton extends StatelessWidget {
  const LogoutButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Se déconnecter',
      onPressed: () async {
        final ok = await confirmDialog(
          context,
          title: 'Déconnexion',
          message: 'Voulez-vous vraiment vous déconnecter ?',
          confirmLabel: 'Se déconnecter',
        );
        if (ok) {
          try {
            await AuthService.signOut();
          } catch (error) {
            if (context.mounted) showError(context, error);
          }
        }
      },
      icon: const Icon(Icons.logout_rounded),
    );
  }
}

class ShellAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ShellAppBar({
    super.key,
    required this.title,
    required this.profile,
  });

  final String title;
  final AppProfile profile;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      actions: [
        NotificationBell(profile: profile),
        LogoutButton(),
        const SizedBox(width: 4),
      ],
    );
  }
}
