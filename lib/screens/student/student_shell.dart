import 'package:flutter/material.dart';

import '../../core/utils.dart';
import '../../models/people.dart';
import '../../services/school_service.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/common.dart';
import '../../widgets/refreshable_indexed_stack.dart';
import '../shared/profile_page.dart';
import 'student_absences_page.dart';
import 'student_justifications_page.dart';
import 'student_timetable_page.dart';
import 'student_today_page.dart';

class StudentShell extends StatefulWidget {
  const StudentShell({super.key, required this.profile});

  final AppProfile profile;

  @override
  State<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<StudentShell> {
  int _index = 0;
  late AppProfile _profile;
  late Future<Etudiant?> _studentFuture;

  static const _titles = [
    'Aujourd’hui',
    'Emploi du temps',
    'Mes absences',
    'Justificatifs',
    'Mon profil',
  ];

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
    _studentFuture = SchoolService.etudiantForProfile(widget.profile.id);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Etudiant?>(
      future: _studentFuture,
      builder: (context, snapshot) {
        final student = snapshot.data;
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
                        _studentFuture = SchoolService.etudiantForProfile(
                          widget.profile.id,
                        );
                      }),
                    )
                  : student == null
                      ? const EmptyState(
                          icon: Icons.badge_outlined,
                          message: 'Votre fiche étudiant est introuvable. '
                              'Contactez l’administrateur.',
                        )
                      : RefreshableIndexedStack(
                          index: _index,
                          children: [
                            StudentTodayPage(etudiant: student),
                            StudentTimetablePage(etudiant: student),
                            StudentAbsencesPage(etudiant: student),
                            StudentJustificationsPage(etudiant: student),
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
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month),
                label: 'Emploi du temps',
              ),
              NavigationDestination(
                icon: Icon(Icons.fact_check_outlined),
                selectedIcon: Icon(Icons.fact_check),
                label: 'Absences',
              ),
              NavigationDestination(
                icon: Icon(Icons.verified_outlined),
                selectedIcon: Icon(Icons.verified),
                label: 'Justificatifs',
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
