import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/attendance.dart';
import '../../models/people.dart';
import '../../services/justification_service.dart';
import '../../widgets/common.dart';
import '../shared/open_file.dart';

class StudentJustificationsPage extends StatefulWidget {
  const StudentJustificationsPage({super.key, required this.etudiant});

  final Etudiant etudiant;

  @override
  State<StudentJustificationsPage> createState() =>
      _StudentJustificationsPageState();
}

class _StudentJustificationsPageState extends State<StudentJustificationsPage> {
  late Future<List<Justificatif>> _future;
  String _filter = 'tous';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = JustificationService.forStudent(widget.etudiant.id);
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      onRefresh: () async => setState(_reload),
      children: [
        PageHeader(
          title: 'Mes justificatifs',
          subtitle: 'Suivez l’état de vos demandes de justification.',
          icon: Icons.verified_outlined,
          action: IconButton(
            tooltip: 'Actualiser',
            onPressed: () => setState(_reload),
            icon: const Icon(Icons.refresh),
          ),
        ),
        AsyncView<List<Justificatif>>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (items) {
            final pending =
                items.where((i) => i.statut == kJustificatifEnAttente).length;
            final accepted =
                items.where((i) => i.statut == kJustificatifAccepte).length;
            final refused =
                items.where((i) => i.statut == kJustificatifRefuse).length;

            final filtered = _filter == 'tous'
                ? items
                : items.where((i) => i.statut == _filter).toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: softColor(AppTheme.primary),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.folder_shared_outlined,
                          color: AppTheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${items.length} justificatif(s) soumis',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        '$pending en attente',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 720 ? 3 : 1;
                    final width =
                        (constraints.maxWidth - (columns - 1) * 12) / columns;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: width,
                          child: StatCard(
                            label: 'En attente',
                            value: '$pending',
                            icon: Icons.hourglass_top_outlined,
                            color: const Color(0xFFB45309),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: StatCard(
                            label: 'Acceptés',
                            value: '$accepted',
                            icon: Icons.check_circle_outline,
                            color: const Color(0xFF15803D),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: StatCard(
                            label: 'Refusés',
                            value: '$refused',
                            icon: Icons.cancel_outlined,
                            color: const Color(0xFFB91C1C),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _chip('Tous', 'tous'),
                    _chip('En attente', kJustificatifEnAttente),
                    _chip('Acceptés', kJustificatifAccepte),
                    _chip('Refusés', kJustificatifRefuse),
                  ],
                ),
                const SizedBox(height: 16),
                if (filtered.isEmpty)
                  const EmptyState(
                    icon: Icons.verified_outlined,
                    message: 'Aucun justificatif dans cette catégorie.',
                  )
                else
                  ...filtered.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildCard(item),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _chip(String label, String value) {
    return ChoiceChip(
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  Widget _buildCard(Justificatif item) {
    final seance = item.seance;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  seance?.matiereName ?? 'Matière',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              StatusChip(status: item.statut),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${seance?.classeName ?? 'Classe'} · '
            '${seance != null ? formatDateWithWeekday(seance.dateSeance) : '—'}'
            '${seance != null ? ' · ${seance.horaireLabel}' : ''}',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              item.motif,
              style: TextStyle(color: Colors.grey.shade800, fontSize: 13),
            ),
          ),
          if (item.dateSoumission != null) ...[
            const SizedBox(height: 8),
            Text(
              'Soumis le ${formatDate(item.dateSoumission!)}',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 11.5),
            ),
          ],
          if (item.commentaire != null &&
              item.commentaire!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: softColor(
                  item.statut == kJustificatifRefuse
                      ? const Color(0xFFB91C1C)
                      : const Color(0xFF15803D),
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Commentaire : ${item.commentaire}',
                style: TextStyle(
                  color: item.statut == kJustificatifRefuse
                      ? Colors.red.shade800
                      : Colors.green.shade800,
                  fontSize: 12,
                ),
              ),
            ),
          ],
          if (item.fichierUrl != null) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () => openJustificatifFile(context, item),
              icon: const Icon(Icons.attach_file, size: 17),
              label: const Text('Ouvrir la pièce jointe'),
            ),
          ],
        ],
      ),
    );
  }
}
