import 'package:flutter/material.dart';

import '../../core/utils.dart';
import '../../models/academic.dart';
import '../../models/people.dart';
import '../../services/schedule_service.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';
import 'student_session_sheet.dart';

class StudentTodayPage extends StatefulWidget {
  const StudentTodayPage({super.key, required this.etudiant});

  final Etudiant etudiant;

  @override
  State<StudentTodayPage> createState() => _StudentTodayPageState();
}

class _StudentTodayPageState extends State<StudentTodayPage> {
  late Future<_StudentTodayData> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = _load();
  }

  Future<_StudentTodayData> _load() async {
    final semester = await SchoolService.activeSemester();
    if (semester == null || widget.etudiant.classeId == null) {
      return const _StudentTodayData(semester: null, seances: []);
    }
    final sessions = await ScheduleService.seancesForClasse(
      widget.etudiant.classeId!,
      semestreId: semester.id,
      date: DateTime.now(),
    );
    return _StudentTodayData(semester: semester, seances: sessions);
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
          title: 'Aujourd’hui',
          subtitle: formatDateWithWeekday(DateTime.now()),
          icon: Icons.today_outlined,
          action: IconButton(
            tooltip: 'Actualiser',
            onPressed: () => setState(_reload),
            icon: const Icon(Icons.refresh),
          ),
        ),
        AsyncView<_StudentTodayData>(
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
                          '${widget.etudiant.classe?.nom ?? 'Ma classe'}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      StatusChip(status: data.semester!.statut),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (data.seances.isEmpty)
                  const EmptyState(
                    icon: Icons.free_breakfast_outlined,
                    message: 'Aucune séance prévue aujourd’hui.',
                  )
                else ...[
                  SectionTitle('${data.seances.length} séance(s) aujourd’hui'),
                  ...data.seances.map(
                    (seance) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SeanceTile(
                        seance: seance,
                        onTap: () => _open(seance),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _StudentTodayData {
  const _StudentTodayData({required this.semester, required this.seances});

  final Semestre? semester;
  final List<Seance> seances;
}
