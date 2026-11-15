import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/attendance.dart';
import '../../models/people.dart';
import '../../services/justification_service.dart';
import '../../widgets/common.dart';

class TeacherJustificationsPage extends StatefulWidget {
  const TeacherJustificationsPage({super.key, required this.enseignant});

  final Enseignant enseignant;

  @override
  State<TeacherJustificationsPage> createState() =>
      _TeacherJustificationsPageState();
}

class _TeacherJustificationsPageState
    extends State<TeacherJustificationsPage> {
  late Future<List<Justificatif>> _future;
  String _filter = kJustificatifEnAttente;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = JustificationService.forTeacher(widget.enseignant.id);
  }

  Future<void> _openFile(Justificatif justificatif) async {
    try {
      final url = await JustificationService.fileUrl(justificatif);
      if (url == null) {
        if (mounted) {
          showError(context, Exception('Aucun fichier joint.'));
        }
        return;
      }
      final launched = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        showError(context, Exception('Impossible d’ouvrir le fichier.'));
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _decide(Justificatif justificatif, String statut) async {
    final comment = await showDialog<String>(
      context: context,
      builder: (_) => _CommentDialog(
        title: statut == kJustificatifAccepte
            ? 'Accepter le justificatif'
            : 'Refuser le justificatif',
        confirmLabel: statut == kJustificatifAccepte ? 'Accepter' : 'Refuser',
        destructive: statut == kJustificatifRefuse,
      ),
    );
    if (comment == null) return;
    try {
      await JustificationService.decide(
        justificatif: justificatif,
        statut: statut,
        commentaire: comment,
      );
      if (mounted) {
        setState(_reload);
        showSuccess(
          context,
          statut == kJustificatifAccepte
              ? 'Justificatif accepté.'
              : 'Justificatif refusé.',
        );
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      onRefresh: () async => setState(_reload),
      children: [
        PageHeader(
          title: 'Justificatifs',
          subtitle: 'Traitez les justificatifs de vos séances.',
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
            final filtered = items.where((item) {
              if (_filter == 'tous') return true;
              return item.statut == _filter;
            }).toList();
            final pending =
                items.where((i) => i.statut == kJustificatifEnAttente).length;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: softColor(const Color(0xFFB45309)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.hourglass_top_outlined,
                          color: Color(0xFFB45309),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '$pending justificatif(s) en attente',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        '${items.length} au total',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _chip('En attente', kJustificatifEnAttente),
                    _chip('Tous', 'tous'),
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
    final selected = _filter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  Widget _buildCard(Justificatif item) {
    final seance = item.seance;
    final etudiant = item.etudiant;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  etudiant?.name ?? 'Étudiant',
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
            '${seance?.matiereName ?? 'Matière'} · '
            '${seance?.classeName ?? 'Classe'} · '
            '${seance != null ? formatDate(seance.dateSeance) : '—'}',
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
          if (item.commentaire != null &&
              item.commentaire!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Commentaire : ${item.commentaire}',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              if (item.fichierUrl != null)
                TextButton.icon(
                  onPressed: () => _openFile(item),
                  icon: const Icon(Icons.attach_file, size: 17),
                  label: const Text('Fichier'),
                ),
              const Spacer(),
              if (item.statut == kJustificatifEnAttente) ...[
                OutlinedButton.icon(
                  onPressed: () => _decide(item, kJustificatifRefuse),
                  icon: const Icon(Icons.close, size: 17),
                  label: const Text('Refuser'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => _decide(item, kJustificatifAccepte),
                  icon: const Icon(Icons.check, size: 17),
                  label: const Text('Accepter'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _CommentDialog extends StatefulWidget {
  const _CommentDialog({
    required this.title,
    required this.confirmLabel,
    required this.destructive,
  });

  final String title;
  final String confirmLabel;
  final bool destructive;

  @override
  State<_CommentDialog> createState() => _CommentDialogState();
}

class _CommentDialogState extends State<_CommentDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 400,
        child: TextField(
          controller: _controller,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Commentaire (optionnel)',
            alignLabelWithHint: true,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          style: widget.destructive
              ? FilledButton.styleFrom(backgroundColor: Colors.red.shade700)
              : null,
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
