import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/academic.dart';
import '../../services/attendance_service.dart';
import '../../widgets/common.dart';

/// Affiche les détails d'une séance et l'action « Faire l'appel ».
/// Retourne `true` lorsque l'enseignant choisit de faire l'appel.
Future<bool?> showSeanceActionSheet(
  BuildContext context, {
  required Seance seance,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _SeanceActionSheet(seance: seance),
  );
}

class _SeanceActionSheet extends StatefulWidget {
  const _SeanceActionSheet({required this.seance});

  final Seance seance;

  @override
  State<_SeanceActionSheet> createState() => _SeanceActionSheetState();
}

class _SeanceActionSheetState extends State<_SeanceActionSheet> {
  late final Future<Set<String>> _delayFuture =
      AttendanceService.delayStudentIdsForSeance(widget.seance.id);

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
            const SizedBox(height: 12),
            FutureBuilder<Set<String>>(
              future: _delayFuture,
              builder: (context, snapshot) {
                final count = snapshot.data?.length ?? 0;
                if (count == 0) return const SizedBox.shrink();
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule_outlined,
                        color: Colors.orange.shade800,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '$count étudiant(s) ont annoncé un retard.',
                          style: TextStyle(
                            color: Colors.orange.shade900,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: Icon(
                seance.isClosed ? Icons.edit_outlined : Icons.how_to_reg_outlined,
              ),
              label: Text(
                seance.isClosed ? 'Modifier l’appel' : 'Faire l’appel',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
