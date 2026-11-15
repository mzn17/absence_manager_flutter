import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/academic.dart';
import '../../models/people.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';
import 'teacher_class_detail_page.dart';

class TeacherClassesPage extends StatefulWidget {
  const TeacherClassesPage({super.key, required this.enseignant});

  final Enseignant enseignant;

  @override
  State<TeacherClassesPage> createState() => _TeacherClassesPageState();
}

class _TeacherClassesPageState extends State<TeacherClassesPage> {
  late Future<_ClassesData> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = _load();
  }

  Future<_ClassesData> _load() async {
    final semester = await SchoolService.activeSemester();
    if (semester == null) {
      return const _ClassesData(semester: null, groups: []);
    }
    final assignments = await SchoolService.affectations(
      enseignantId: widget.enseignant.id,
      semestreId: semester.id,
    );
    final active = assignments.where((a) => a.active).toList();
    final grouped = <String, List<Affectation>>{};
    for (final assignment in active) {
      grouped.putIfAbsent(assignment.classeId, () => []).add(assignment);
    }
    final groups = grouped.values
        .where((items) => items.isNotEmpty && items.first.classe != null)
        .map(
          (items) => _ClassGroup(
            classe: items.first.classe!,
            assignments: items,
          ),
        )
        .toList();
    groups.sort(
      (a, b) => a.classe.nom.toLowerCase().compareTo(
            b.classe.nom.toLowerCase(),
          ),
    );
    return _ClassesData(semester: semester, groups: groups);
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      onRefresh: () async => setState(_reload),
      children: [
        PageHeader(
          title: 'Mes classes',
          subtitle: 'Cliquez sur une classe pour afficher son emploi du temps.',
          icon: Icons.groups_outlined,
          action: IconButton(
            tooltip: 'Actualiser',
            onPressed: () => setState(_reload),
            icon: const Icon(Icons.refresh),
          ),
        ),
        AsyncView<_ClassesData>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (data) {
            if (data.semester == null) {
              return const EmptyState(
                icon: Icons.event_busy_outlined,
                message: 'Aucun semestre actif.',
              );
            }
            if (data.groups.isEmpty) {
              return const EmptyState(
                icon: Icons.groups_outlined,
                message: 'Aucune classe ne vous est affectée pour ce semestre.',
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Row(
                    children: [
                      const Icon(Icons.event_available_outlined),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${data.semester!.libelle} · '
                          '${data.semester!.anneeUniversitaire}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      StatusChip(status: data.semester!.statut),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ...data.groups.map(
                  (group) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => TeacherClassDetailPage(
                              enseignant: widget.enseignant,
                              classe: group.classe,
                              semester: data.semester!,
                            ),
                          ),
                        );
                        if (mounted) setState(_reload);
                      },
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: softColor(AppTheme.primary),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.groups_outlined,
                              color: AppTheme.primary,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  group.classe.nom,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  group.assignments
                                      .map((a) => a.matiereName)
                                      .join(' · '),
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ClassesData {
  const _ClassesData({required this.semester, required this.groups});

  final Semestre? semester;
  final List<_ClassGroup> groups;
}

class _ClassGroup {
  const _ClassGroup({required this.classe, required this.assignments});

  final Classe classe;
  final List<Affectation> assignments;
}
