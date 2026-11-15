import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/academic.dart';
import '../../models/people.dart';
import '../../models/report.dart';
import '../../services/report_service.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';

class TeacherStatsPage extends StatefulWidget {
  const TeacherStatsPage({super.key, required this.enseignant});

  final Enseignant enseignant;

  @override
  State<TeacherStatsPage> createState() => _TeacherStatsPageState();
}

class _TeacherStatsPageState extends State<TeacherStatsPage> {
  late Future<_TeacherStatsData> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = _load();
  }

  Future<_TeacherStatsData> _load() async {
    final semester = await SchoolService.activeSemester();
    if (semester == null) {
      return const _TeacherStatsData(semester: null, bundle: null);
    }
    final bundle = await ReportService.build(
      semestre: semester,
      enseignantId: widget.enseignant.id,
    );
    return _TeacherStatsData(semester: semester, bundle: bundle);
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      onRefresh: () async => setState(_reload),
      children: [
        PageHeader(
          title: 'Statistiques',
          subtitle: 'Suivi des absences de vos classes.',
          icon: Icons.bar_chart_outlined,
          action: IconButton(
            tooltip: 'Actualiser',
            onPressed: () => setState(_reload),
            icon: const Icon(Icons.refresh),
          ),
        ),
        AsyncView<_TeacherStatsData>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (data) {
            if (data.semester == null || data.bundle == null) {
              return const EmptyState(
                icon: Icons.event_busy_outlined,
                message: 'Aucun semestre actif.',
              );
            }
            final bundle = data.bundle!;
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
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 800 ? 4 : 2;
                    final width =
                        (constraints.maxWidth - (columns - 1) * 12) / columns;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: width,
                          child: StatCard(
                            label: 'Séances',
                            value: '${bundle.sessionCount}',
                            icon: Icons.event_available_outlined,
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: StatCard(
                            label: 'Absences',
                            value: '${bundle.totalAbsences}',
                            icon: Icons.person_off_outlined,
                            color: const Color(0xFFB91C1C),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: StatCard(
                            label: 'Justifiées',
                            value: '${bundle.totalJustifiees}',
                            icon: Icons.verified_outlined,
                            color: const Color(0xFF15803D),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: StatCard(
                            label: 'Non justifiées',
                            value: '${bundle.totalNonJustifiees}',
                            icon: Icons.report_gmailerrorred_outlined,
                            color: const Color(0xFFB45309),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                if (bundle.rows.isEmpty)
                  const EmptyState(
                    icon: Icons.bar_chart_outlined,
                    message: 'Aucune donnée pour ce semestre.',
                  )
                else ...[
                  SectionTitle('Répartition par classe et matière'),
                  ..._buildSubjectGroups(bundle),
                  SectionTitle('Étudiants les plus absents'),
                  ..._buildStudentRanking(bundle),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  List<Widget> _buildSubjectGroups(ReportBundle bundle) {
    final groups = <String, List<ReportRow>>{};
    for (final row in bundle.rows) {
      final key = '${row.classeId}|${row.matiereId}';
      groups.putIfAbsent(key, () => []).add(row);
    }
    final keys = groups.keys.toList()
      ..sort((a, b) {
        final rowA = groups[a]!.first;
        final rowB = groups[b]!.first;
        return '${rowA.classe}${rowA.matiere}'
            .toLowerCase()
            .compareTo('${rowB.classe}${rowB.matiere}'.toLowerCase());
      });

    return keys.map((key) {
      final rows = groups[key]!;
      final first = rows.first;
      final absences = rows.fold<int>(0, (sum, row) => sum + row.absences);
      final justified = rows.fold<int>(0, (sum, row) => sum + row.justifiees);
      final students = rows.length;
      final rate = students == 0 ? 0.0 : absences / (first.totalSeances * students);
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${first.classe} · ${first.matiere}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    '$absences absence(s)',
                    style: TextStyle(
                      color: const Color(0xFFB91C1C),
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                '${first.enseignant} · $students étudiant(s) · '
                '${first.totalSeances} séance(s) · $justified justifiée(s)',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: LinearProgressIndicator(
                  value: rate.clamp(0.0, 1.0),
                  minHeight: 7,
                  backgroundColor: const Color(0xFFF1F5F9),
                  color: rate >= 0.2
                      ? const Color(0xFFB91C1C)
                      : AppTheme.primary,
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }

  List<Widget> _buildStudentRanking(ReportBundle bundle) {
    final map = <String, _StudentAgg>{};
    for (final row in bundle.rows) {
      final agg = map.putIfAbsent(
        row.numeroEtudiant.isEmpty ? row.etudiant : row.numeroEtudiant,
        () => _StudentAgg(row.etudiant, row.classe),
      );
      agg.absences += row.absences;
      agg.justified += row.justifiees;
    }
    final all = map.values.toList()
      ..sort((a, b) => b.absences.compareTo(a.absences));
    final top = all.where((s) => s.absences > 0).take(10).toList();
    if (top.isEmpty) {
      return [
        const EmptyState(
          icon: Icons.emoji_events_outlined,
          message: 'Aucune absence enregistrée. 🎉',
        ),
      ];
    }
    return [
      for (var index = 0; index < top.length; index++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: index < 3
                      ? softColor(const Color(0xFFB91C1C))
                      : const Color(0xFFF1F5F9),
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      color: index < 3
                          ? const Color(0xFFB91C1C)
                          : Colors.grey.shade700,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        top[index].name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        top[index].classe,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${top[index].absences} abs.',
                  style: const TextStyle(
                    color: Color(0xFFB91C1C),
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }
}

class _TeacherStatsData {
  const _TeacherStatsData({required this.semester, required this.bundle});

  final Semestre? semester;
  final ReportBundle? bundle;
}

class _StudentAgg {
  _StudentAgg(this.name, this.classe);

  final String name;
  final String classe;
  int absences = 0;
  int justified = 0;
}
