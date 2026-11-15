import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/academic.dart';
import '../../models/people.dart';
import '../../services/schedule_service.dart';
import '../../widgets/common.dart';
import 'attendance_page.dart';
import 'seance_action_sheet.dart';

class TeacherClassDetailPage extends StatefulWidget {
  const TeacherClassDetailPage({
    super.key,
    required this.enseignant,
    required this.classe,
    required this.semester,
  });

  final Enseignant enseignant;
  final Classe classe;
  final Semestre semester;

  @override
  State<TeacherClassDetailPage> createState() => _TeacherClassDetailPageState();
}

class _TeacherClassDetailPageState extends State<TeacherClassDetailPage> {
  late Future<_ClassDetailData> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = _load();
  }

  Future<_ClassDetailData> _load() async {
    final results = await Future.wait<dynamic>([
      ScheduleService.creneauxForClasse(
        widget.classe.id,
        widget.semester.id,
      ),
      ScheduleService.seancesForClasse(
        widget.classe.id,
        semestreId: widget.semester.id,
      ),
    ]);
    final allSessions = results[1] as List<Seance>;
    final mySessions = allSessions
        .where((s) => s.affectation?.enseignantId == widget.enseignant.id)
        .toList();
    return _ClassDetailData(
      creneaux: results[0] as List<Creneau>,
      seances: mySessions,
    );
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
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Classe ${widget.classe.nom}'),
          actions: [
            IconButton(
              tooltip: 'Actualiser',
              onPressed: () => setState(_reload),
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Emploi du temps'),
              Tab(text: 'Séances'),
            ],
          ),
        ),
        body: AsyncView<_ClassDetailData>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (data) => TabBarView(
            children: [
              _buildSlots(data),
              _buildSessions(data),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSlots(_ClassDetailData data) {
    final grouped = <int, List<Creneau>>{};
    for (final slot in data.creneaux) {
      grouped.putIfAbsent(slot.jourSemaine, () => []).add(slot);
    }
    if (data.creneaux.isEmpty) {
      return const EmptyState(
        icon: Icons.calendar_today_outlined,
        message: 'Aucun créneau pour cette classe.',
      );
    }
    return AppPage(
      children: [
        AppCard(
          child: Row(
            children: [
              const Icon(Icons.event_note_outlined),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${widget.semester.libelle} · ${widget.semester.periodLabel}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ...kWeekdays.keys.map((day) {
          final slots = grouped[day];
          if (slots == null || slots.isEmpty) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(kWeekdays[day]!),
              ...slots.map(
                (slot) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    child: Row(
                      children: [
                        Container(
                          width: 80,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: softColor(AppTheme.primary),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            slot.horaireLabel,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppTheme.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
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
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildSessions(_ClassDetailData data) {
    if (data.seances.isEmpty) {
      return const EmptyState(
        icon: Icons.event_note_outlined,
        message: 'Aucune séance pour vos matières dans cette classe.',
      );
    }
    final grouped = <String, List<Seance>>{};
    for (final seance in data.seances) {
      grouped.putIfAbsent(dbDate(seance.dateSeance), () => []).add(seance);
    }
    final keys = grouped.keys.toList()..sort();
    return AppPage(
      children: [
        for (final key in keys) ...[
          SectionTitle(
            formatDateWithWeekday(grouped[key]!.first.dateSeance),
          ),
          ...grouped[key]!.map(
            (seance) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SeanceTile(
                seance: seance,
                onTap: () => _openSeance(seance),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ClassDetailData {
  const _ClassDetailData({required this.creneaux, required this.seances});

  final List<Creneau> creneaux;
  final List<Seance> seances;
}
