import 'package:flutter/material.dart';

import '../../core/utils.dart';
import '../../models/academic.dart';
import '../../models/people.dart';
import '../../services/schedule_service.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';
import 'attendance_page.dart';
import 'seance_action_sheet.dart';

class TeacherTodayPage extends StatefulWidget {
  const TeacherTodayPage({super.key, required this.enseignant});

  final Enseignant enseignant;

  @override
  State<TeacherTodayPage> createState() => _TeacherTodayPageState();
}

class _TeacherTodayPageState extends State<TeacherTodayPage> {
  late Future<_TodayData> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = _load();
  }

  Future<_TodayData> _load() async {
    final semester = await SchoolService.activeSemester();
    if (semester == null) {
      return const _TodayData(semester: null, seances: []);
    }
    final sessions = await ScheduleService.seancesForTeacher(
      widget.enseignant.id,
      semestreId: semester.id,
      date: DateTime.now(),
    );
    return _TodayData(semester: semester, seances: sessions);
  }

  Future<void> _openSeance(Seance seance) async {
    final go = await showSeanceActionSheet(context, seance: seance);
    if (go != true || !mounted) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AttendancePage(seance: seance),
      ),
    );
    if (saved == true) setState(_reload);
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
        AsyncView<_TodayData>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (data) {
            if (data.semester == null) {
              return const EmptyState(
                icon: Icons.event_busy_outlined,
                message: 'Aucun semestre actif. Contactez l’administrateur.',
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
                if (data.seances.isEmpty)
                  const EmptyState(
                    icon: Icons.free_breakfast_outlined,
                    message: 'Aucune séance prévue aujourd’hui.',
                  )
                else ...[
                  SectionTitle(
                    '${data.seances.length} séance(s) aujourd’hui',
                  ),
                  ...data.seances.map(
                    (seance) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SeanceTile(
                        seance: seance,
                        onTap: () => _openSeance(seance),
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

class _TodayData {
  const _TodayData({required this.semester, required this.seances});

  final Semestre? semester;
  final List<Seance> seances;
}
