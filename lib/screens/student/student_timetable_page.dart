import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/academic.dart';
import '../../models/people.dart';
import '../../services/schedule_service.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';
import 'student_session_sheet.dart';

class StudentTimetablePage extends StatefulWidget {
  const StudentTimetablePage({super.key, required this.etudiant});

  final Etudiant etudiant;

  @override
  State<StudentTimetablePage> createState() => _StudentTimetablePageState();
}

class _StudentTimetablePageState extends State<StudentTimetablePage> {
  late Future<_StudentTimetableData> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = _load();
  }

  Future<_StudentTimetableData> _load() async {
    final semester = await SchoolService.activeSemester();
    if (semester == null || widget.etudiant.classeId == null) {
      return const _StudentTimetableData(
        semester: null,
        creneaux: [],
        seances: [],
      );
    }
    final results = await Future.wait<dynamic>([
      ScheduleService.creneauxForClasse(
        widget.etudiant.classeId!,
        semester.id,
      ),
      ScheduleService.seancesForClasse(
        widget.etudiant.classeId!,
        semestreId: semester.id,
      ),
    ]);
    return _StudentTimetableData(
      semester: semester,
      creneaux: results[0] as List<Creneau>,
      seances: results[1] as List<Seance>,
    );
  }

  Future<void> _open(Seance seance) async {
    final changed = await showStudentSessionSheet(
      context,
      seance: seance,
      etudiant: widget.etudiant,
    );
    if (changed == true && mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      onRefresh: () async => setState(_reload),
      children: [
        PageHeader(
          title: 'Emploi du temps',
          subtitle: widget.etudiant.classe?.displayName ?? 'Ma classe',
          icon: Icons.calendar_month_outlined,
          action: IconButton(
            tooltip: 'Actualiser',
            onPressed: () => setState(_reload),
            icon: const Icon(Icons.refresh),
          ),
        ),
        AsyncView<_StudentTimetableData>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (data) {
            if (data.semester == null) {
              return EmptyState(
                icon: Icons.event_busy_outlined,
                message: widget.etudiant.classeId == null
                    ? 'Vous n’êtes inscrit dans aucune classe.'
                    : 'Aucun semestre actif.',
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
                const SizedBox(height: 8),
                SectionTitle('Planning hebdomadaire'),
                if (data.creneaux.isEmpty)
                  const EmptyState(
                    icon: Icons.calendar_today_outlined,
                    message: 'L’emploi du temps n’est pas encore disponible.',
                  )
                else
                  ..._buildWeek(data.creneaux),
                const SizedBox(height: 8),
                SectionTitle('Séances datées'),
                if (data.seances.isEmpty)
                  const EmptyState(
                    icon: Icons.event_note_outlined,
                    message: 'Aucune séance générée pour le moment.',
                  )
                else
                  ..._buildSessions(data.seances),
              ],
            );
          },
        ),
      ],
    );
  }

  List<Widget> _buildWeek(List<Creneau> creneaux) {
    final grouped = <int, List<Creneau>>{};
    for (final slot in creneaux.where((s) => s.active)) {
      grouped.putIfAbsent(slot.jourSemaine, () => []).add(slot);
    }
    final widgets = <Widget>[];
    for (final day in kWeekdays.keys) {
      final slots = grouped[day];
      if (slots == null || slots.isEmpty) continue;
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 6),
          child: Text(
            kWeekdays[day]!,
            style: TextStyle(
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      );
      for (final slot in slots) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              child: Row(
                children: [
                  Container(
                    width: 78,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: softColor(AppTheme.primary),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      slot.horaireLabel,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          slot.affectation?.matiereName ?? 'Matière',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          slot.affectation?.enseignantName ?? '',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
    }
    return widgets;
  }

  List<Widget> _buildSessions(List<Seance> seances) {
    final grouped = <String, List<Seance>>{};
    for (final seance in seances) {
      grouped.putIfAbsent(dbDate(seance.dateSeance), () => []).add(seance);
    }
    final keys = grouped.keys.toList()..sort();
    return [
      for (final key in keys) ...[
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 6),
          child: Text(
            formatDateWithWeekday(grouped[key]!.first.dateSeance),
            style: TextStyle(
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
        ...grouped[key]!.map(
          (seance) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SeanceTile(
              seance: seance,
              onTap: () => _open(seance),
            ),
          ),
        ),
      ],
    ];
  }
}

class _StudentTimetableData {
  const _StudentTimetableData({
    required this.semester,
    required this.creneaux,
    required this.seances,
  });

  final Semestre? semester;
  final List<Creneau> creneaux;
  final List<Seance> seances;
}
