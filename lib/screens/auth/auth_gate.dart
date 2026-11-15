import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/people.dart';
import '../../services/auth_service.dart';
import '../admin/admin_shell.dart';
import '../student/student_shell.dart';
import '../teacher/teacher_shell.dart';
import 'login_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  AppProfile? _profile;
  bool _loading = true;
  String? _error;
  String? _userId;
  StreamSubscription<AuthState>? _subscription;

  @override
  void initState() {
    super.initState();
    _loadSession();
    _subscription = AuthService.authChanges.listen((_) => _loadSession());
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _loadSession() async {
    final user = AuthService.currentUser;
    if (user == null) {
      if (!mounted) return;
      setState(() {
        _userId = null;
        _profile = null;
        _loading = false;
        _error = null;
      });
      return;
    }

    if (_userId == user.id && _profile != null && !_loading) {
      return;
    }

    if (mounted) {
      setState(() {
        _userId = user.id;
        _loading = true;
        _error = null;
      });
    }

    try {
      final profile = await AuthService.fetchProfile(user.id);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _profile = profile;
        if (profile == null) {
          _error =
              'Votre compte existe mais son profil est introuvable. '
              'Vérifiez que le script SQL (trigger profiles) a bien été exécuté.';
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = errorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (AuthService.currentUser == null) {
      return const LoginScreen();
    }
    if (_loading) return const _SplashScreen();
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.person_off_outlined,
                    size: 54,
                    color: Colors.grey,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _loadSession,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Réessayer'),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => AuthService.signOut(),
                    child: const Text('Se déconnecter'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final profile = _profile;
    if (profile == null) return const _SplashScreen();

    switch (profile.role) {
      case 'admin':
        return AdminShell(profile: profile);
      case 'enseignant':
        return TeacherShell(profile: profile);
      case 'etudiant':
        return StudentShell(profile: profile);
      default:
        return const _SplashScreen();
    }
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: softColor(AppTheme.primary),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(
                Icons.fact_check_outlined,
                size: 42,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'AbsenceManager',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 18),
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}
