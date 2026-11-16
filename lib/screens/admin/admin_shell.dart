import 'package:flutter/material.dart';

import '../../models/people.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/refreshable_indexed_stack.dart';
import '../shared/profile_page.dart';
import 'assignments_page.dart';
import 'classes_page.dart';
import 'dashboard_page.dart';
import 'history_page.dart';
import 'reports_page.dart';
import 'semesters_page.dart';
import 'students_page.dart';
import 'subjects_page.dart';
import 'teachers_page.dart';
import 'timetable_page.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.profile});

  final AppProfile profile;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;
  late AppProfile _profile;

  static const _items = [
    _NavItem('Tableau de bord', Icons.dashboard_outlined, Icons.dashboard),
    _NavItem('Semestres', Icons.event_note_outlined, Icons.event_note),
    _NavItem('Classes', Icons.groups_outlined, Icons.groups),
    _NavItem('Matières', Icons.menu_book_outlined, Icons.menu_book),
    _NavItem('Enseignants', Icons.co_present_outlined, Icons.co_present),
    _NavItem('Étudiants', Icons.school_outlined, Icons.school),
    _NavItem('Affectations', Icons.assignment_ind_outlined,
        Icons.assignment_ind),
    _NavItem('Emploi du temps', Icons.calendar_month_outlined,
        Icons.calendar_month),
    _NavItem('Rapports', Icons.bar_chart_outlined, Icons.bar_chart),
    _NavItem('Historique', Icons.history, Icons.history_toggle_off),
    _NavItem('Mon profil', Icons.person_outline, Icons.person),
  ];

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
  }

  List<Widget> get _pages => [
        const DashboardPage(),
        const SemestersPage(),
        const ClassesPage(),
        const SubjectsPage(),
        const TeachersPage(),
        const StudentsPage(),
        const AssignmentsPage(),
        const TimetablePage(),
        const ReportsPage(),
        const HistoryPage(),
        ProfilePage(
          profile: _profile,
          onUpdated: (profile) => setState(() => _profile = profile),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = size.width;
    // Les 11 entrées du rail demandent environ 720 px de haut : en dessous on
    // garde le tiroir (scrollable) pour éviter un débordement vertical.
    final showRail = width >= 850 && size.height >= 740;
    final extendedRail = width >= 1150;

    return Scaffold(
      appBar: ShellAppBar(
        title: _items[_index].label,
        profile: _profile,
      ),
      drawer: showRail ? null : _buildDrawer(),
      body: Row(
        children: [
          if (showRail)
            NavigationRail(
              extended: extendedRail,
              selectedIndex: _index,
              labelType: extendedRail
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              onDestinationSelected: (index) =>
                  setState(() => _index = index),
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: extendedRail
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(Icons.fact_check_outlined),
                          SizedBox(width: 8),
                          Text(
                            'AbsenceManager',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      )
                    : const Icon(Icons.fact_check_outlined),
              ),
              destinations: _items
                  .map(
                    (item) => NavigationRailDestination(
                      icon: Icon(item.icon),
                      selectedIcon: Icon(item.selectedIcon),
                      label: Text(item.label),
                    ),
                  )
                  .toList(),
            ),
          if (showRail) const VerticalDivider(width: 1),
          Expanded(
            child: RefreshableIndexedStack(
              index: _index,
              children: _pages,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer() {
    return NavigationDrawer(
      selectedIndex: _index,
      onDestinationSelected: (index) {
        setState(() => _index = index);
        Navigator.pop(context);
      },
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Row(
            children: [
              const Icon(Icons.fact_check_outlined, color: Color(0xFF2F5BEA)),
              const SizedBox(width: 10),
              const Text(
                'AbsenceManager',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Text(
            '${_profile.fullNameOf}\n${_profile.email}',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
        ),
        const Divider(),
        ..._items.map(
          (item) => NavigationDrawerDestination(
            icon: Icon(item.icon),
            selectedIcon: Icon(item.selectedIcon),
            label: Text(item.label),
          ),
        ),
      ],
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
