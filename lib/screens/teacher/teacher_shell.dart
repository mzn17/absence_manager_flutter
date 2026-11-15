import 'package:flutter/material.dart';

import '../../core/utils.dart';
import '../../models/people.dart';
import '../../services/school_service.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/common.dart';
import '../../widgets/refreshable_indexed_stack.dart';
import '../shared/profile_page.dart';
import 'teacher_classes_page.dart';
import 'teacher_justifications_page.dart';
import 'teacher_stats_page.dart';
import 'teacher_today_page.dart';

class TeacherShell extends StatefulWidget {
  const TeacherShell({super.key, required this.profile});

  final AppProfile profile;

  @override
  State<TeacherShell> createState() => _TeacherShellState();
}

class _TeacherShellState extends State<TeacherShell> {
  int _index = 0;
  late AppProfile _profile;
  late Future<Enseignant?> _teacherFuture;

  static const _titles = [
    'Aujourd’hui',
    'Mes classes',
    'Justificatifs',
    'Statistiques',
    'Mon profil',
  ];

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
    _teacherFuture = SchoolService.enseignantForProfile(widget.profile.id);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Enseignant?>(
      future: _teacherFuture,
      builder: (context, snapshot) {
        final teacher = snapshot.data;
        return Scaffold(
          appBar: ShellAppBar(
            title: _titles[_index],
            profile: _profile,
          ),
          body: snapshot.connectionState == ConnectionState.waiting
              ? const LoadingState()
              : snapshot.hasError
                  ? ErrorState(
                      message: errorMessage(snapshot.error!),
                      onRetry: () => setState(() {
                        _teacherFuture = SchoolService.enseignantForProfile(
                          widget.profile.id,
                        );
                      }),
                    )
                  : teacher == null
                      ? const EmptyState(
                          icon: Icons.badge_outlined,
                          message: 'Votre fiche enseignant est introuvable. '
                              'Contactez l’administrateur.',
                        )
                      : RefreshableIndexedStack(
                          index: _index,
                          children: [
                            TeacherTodayPage(enseignant: teacher),
                            TeacherClassesPage(enseignant: teacher),
                            TeacherJustificationsPage(enseignant: teacher),
                            TeacherStatsPage(enseignant: teacher),
                            ProfilePage(
                              profile: _profile,
                              onUpdated: (profile) =>
                                  setState(() => _profile = profile),
                            ),
                          ],
                        ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (index) =>
                setState(() => _index = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.today_outlined),
                selectedIcon: Icon(Icons.today),
                label: 'Aujourd’hui',
              ),
              NavigationDestination(
                icon: Icon(Icons.groups_outlined),
                selectedIcon: Icon(Icons.groups),
                label: 'Classes',
              ),
              NavigationDestination(
                icon: Icon(Icons.verified_outlined),
                selectedIcon: Icon(Icons.verified),
                label: 'Justificatifs',
              ),
              NavigationDestination(
                icon: Icon(Icons.bar_chart_outlined),
                selectedIcon: Icon(Icons.bar_chart),
                label: 'Stats',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profil',
              ),
            ],
          ),
        );
      },
    );
  }
}
