import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/academic.dart';
import '../../models/people.dart';
import '../../services/attendance_service.dart';
import '../../widgets/common.dart';

/// Séance vue par l'étudiant : la seule action disponible est
/// « Je rejoindrai en retard » (RG12).
Future<bool?> showStudentSessionSheet(
  BuildContext context, {
  required Seance seance,
  required Etudiant etudiant,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _StudentSessionSheet(
      seance: seance,
      etudiant: etudiant,
    ),
  );
}

class _StudentSessionSheet extends StatefulWidget {
  const _StudentSessionSheet({required this.seance, required this.etudiant});

  final Seance seance;
  final Etudiant etudiant;

  @override
  State<_StudentSessionSheet> createState() => _StudentSessionSheetState();
}

class _StudentSessionSheetState extends State<_StudentSessionSheet> {
  bool? _announced;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final announced = await AttendanceService.hasAnnouncedDelay(
        seanceId: widget.seance.id,
        etudiantId: widget.etudiant.id,
      );
      if (mounted) setState(() => _announced = announced);
    } catch (_) {
      if (mounted) setState(() => _announced = false);
    }
  }

  Future<void> _announce() async {
    setState(() => _busy = true);
    try {
      await AttendanceService.announceDelay(
        seanceId: widget.seance.id,
        etudiantId: widget.etudiant.id,
      );
      if (!mounted) return;
      showSuccess(context, 'Votre retard a été annoncé à l’enseignant.');
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final seance = widget.seance;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: softColor(AppTheme.primary),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.event_note_outlined,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        seance.matiereName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      Text(
                        '${seance.classeName} · ${seance.enseignantName}',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusChip(
                  status: seance.statut,
                  label: seance.isClosed ? 'Clôturée' : 'Planifiée',
                ),
              ],
            ),
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                children: [
                  InfoLine(
                    icon: Icons.calendar_today_outlined,
                    text: formatDateWithWeekday(seance.dateSeance),
                  ),
                  InfoLine(
                    icon: Icons.schedule_outlined,
                    text: seance.horaireLabel,
                  ),
                  InfoLine(
                    icon: Icons.groups_outlined,
                    text: 'Classe ${seance.classeName}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (seance.isClosed)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lock_outline, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Cette séance est clôturée. Contactez votre '
                        'enseignant pour toute correction.',
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else if (_announced == null)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(8),
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else if (_announced == true)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: softColor(const Color(0xFF15803D)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: Color(0xFF15803D),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Vous avez déjà annoncé votre retard pour cette séance.',
                        style: TextStyle(
                          color: Colors.green.shade800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              FilledButton.icon(
                onPressed: _busy ? null : _announce,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.schedule_outlined),
                label: const Text('Je rejoindrai en retard'),
              ),
          ],
        ),
      ),
    );
  }
}
