import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/academic.dart';
import '../../models/attendance.dart';
import '../../models/people.dart';
import '../../services/attendance_service.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';

class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key, required this.seance});

  final Seance seance;

  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  late Future<_AttendanceData> _future;
  final Map<String, String> _statuts = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_AttendanceData> _load() async {
    final classeId = widget.seance.classeId;
    if (classeId == null) {
      throw Exception('La classe de cette séance est introuvable.');
    }
    final results = await Future.wait<dynamic>([
      SchoolService.etudiantsForClasse(classeId),
      AttendanceService.presencesForSeance(widget.seance.id),
      AttendanceService.delayStudentIdsForSeance(widget.seance.id),
    ]);
    final students = results[0] as List<Etudiant>;
    final presences = results[1] as List<Presence>;
    final delays = results[2] as Set<String>;
    final existing = {for (final p in presences) p.etudiantId: p.statut};

    _statuts.clear();
    for (final student in students) {
      _statuts[student.id] = existing[student.id] ?? kPresencePresent;
    }

    return _AttendanceData(
      students: students,
      delays: delays,
      alreadyClosed: widget.seance.isClosed,
    );
  }

  Future<void> _confirm() async {
    if (_statuts.isEmpty) {
      showError(context, Exception('Aucun étudiant dans cette classe.'));
      return;
    }
    final absent = _statuts.values.where((s) => s == kPresenceAbsent).length;
    final ok = await confirmDialog(
      context,
      title: 'Confirmer l’appel',
      message:
          '${_statuts.length - absent} présent(s) et $absent absent(s) seront '
          'enregistrés pour cette séance.',
      confirmLabel: 'Confirmer',
    );
    if (!ok) return;

    setState(() => _saving = true);
    try {
      await AttendanceService.saveAttendance(
        seance: widget.seance,
        statutsParEtudiant: Map<String, String>.from(_statuts),
      );
      if (mounted) {
        showSuccess(context, 'Appel enregistré. Séance clôturée.');
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Liste d’appel'),
      ),
      body: AsyncView<_AttendanceData>(
        future: _future,
        onRetry: () => setState(() => _future = _load()),
        builder: (data) {
          if (data.students.isEmpty) {
            return const EmptyState(
              icon: Icons.groups_outlined,
              message: 'Aucun étudiant inscrit dans cette classe.',
            );
          }
          return AppPage(
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.seance.matiereName,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        StatusChip(
                          status: widget.seance.statut,
                          label: widget.seance.isClosed
                              ? 'Clôturée'
                              : 'En cours',
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.seance.classeName} · '
                      '${formatDateWithWeekday(widget.seance.dateSeance)} · '
                      '${widget.seance.horaireLabel}',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12.5,
                      ),
                    ),
                    if (data.alreadyClosed) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.lock_outline, size: 16),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Cet appel est déjà clôturé. Vous pouvez le '
                                'corriger : l’enregistrement sera mis à jour.',
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${data.students.length} étudiant(s)',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        for (final student in data.students) {
                          _statuts[student.id] = kPresencePresent;
                        }
                      });
                    },
                    icon: const Icon(Icons.done_all, size: 18),
                    label: const Text('Tout présent'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ...data.students.map((student) {
                final statut = _statuts[student.id] ?? kPresencePresent;
                final isPresent = statut == kPresencePresent;
                final delayed = data.delays.contains(student.id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            ProfileAvatar(
                              profile: student.profile,
                              radius: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    student.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${student.numeroEtudiant} · '
                                    '${student.email}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (delayed)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF7ED),
                                  borderRadius: BorderRadius.circular(100),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.schedule_outlined,
                                      size: 13,
                                      color: Colors.orange.shade800,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Retard annoncé',
                                      style: TextStyle(
                                        color: Colors.orange.shade900,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<String>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: kPresencePresent,
                                label: Text('Présent'),
                                icon: Icon(Icons.check_circle_outline, size: 17),
                              ),
                              ButtonSegment(
                                value: kPresenceAbsent,
                                label: Text('Absent'),
                                icon: Icon(Icons.cancel_outlined, size: 17),
                              ),
                            ],
                            selected: {statut},
                            style: ButtonStyle(
                              visualDensity: VisualDensity.compact,
                              backgroundColor: WidgetStateProperty.resolveWith(
                                (states) {
                                  if (!states.contains(WidgetState.selected)) {
                                    return Colors.white;
                                  }
                                  return isPresent
                                      ? softColor(const Color(0xFF15803D))
                                      : softColor(const Color(0xFFB91C1C));
                                },
                              ),
                              foregroundColor:
                                  WidgetStateProperty.resolveWith((states) {
                                if (!states.contains(WidgetState.selected)) {
                                  return Colors.grey.shade700;
                                }
                                return isPresent
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFFB91C1C);
                              }),
                            ),
                            onSelectionChanged: (selection) {
                              setState(() {
                                _statuts[student.id] = selection.first;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _saving ? null : _confirm,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: Text(
                  _saving ? 'Enregistrement…' : 'Confirmer l’appel',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AttendanceData {
  const _AttendanceData({
    required this.students,
    required this.delays,
    required this.alreadyClosed,
  });

  final List<Etudiant> students;
  final Set<String> delays;
  final bool alreadyClosed;
}
