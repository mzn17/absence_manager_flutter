import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/academic.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';

class SubjectsPage extends StatefulWidget {
  const SubjectsPage({super.key});

  @override
  State<SubjectsPage> createState() => _SubjectsPageState();
}

class _SubjectsPageState extends State<SubjectsPage> {
  late Future<List<Matiere>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = SchoolService.matieres();
  }

  Future<void> _openForm([Matiere? matiere]) async {
    final input = await showDialog<_MatiereInput>(
      context: context,
      builder: (_) => _MatiereDialog(matiere: matiere),
    );
    if (input == null) return;
    try {
      await SchoolService.saveMatiere(
        id: matiere?.id,
        nom: input.nom,
        seuilAbsences: input.seuil,
      );
      if (mounted) {
        setState(_reload);
        showSuccess(context, matiere == null ? 'Matière créée.' : 'Matière modifiée.');
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _delete(Matiere matiere) async {
    final ok = await confirmDialog(
      context,
      title: 'Supprimer la matière',
      message: 'Supprimer « ${matiere.nom} » ? Cette action échouera si la '
          'matière est utilisée dans une affectation.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!ok) return;
    try {
      await SchoolService.deleteMatiere(matiere.id);
      if (mounted) setState(_reload);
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
          title: 'Matières',
          subtitle: 'Définissez les matières et leur seuil d’absences.',
          icon: Icons.menu_book_outlined,
          action: FilledButton.icon(
            onPressed: () => _openForm(),
            icon: const Icon(Icons.add),
            label: const Text('Nouvelle'),
          ),
        ),
        AsyncView<List<Matiere>>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (items) {
            if (items.isEmpty) {
              return EmptyState(
                icon: Icons.menu_book_outlined,
                message: 'Aucune matière enregistrée.',
                action: FilledButton(
                  onPressed: () => _openForm(),
                  child: const Text('Créer une matière'),
                ),
              );
            }
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: items.map((matiere) {
                return SizedBox(
                  width: 330,
                  child: AppCard(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: softColor(const Color(0xFFB45309)),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.menu_book_outlined,
                            color: Color(0xFFB45309),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                matiere.nom,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Seuil : ${matiere.seuilAbsences} absence(s)',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'edit') _openForm(matiere);
                            if (value == 'delete') _delete(matiere);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Modifier')),
                            PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

class _MatiereInput {
  const _MatiereInput(this.nom, this.seuil);

  final String nom;
  final int seuil;
}

class _MatiereDialog extends StatefulWidget {
  const _MatiereDialog({this.matiere});

  final Matiere? matiere;

  @override
  State<_MatiereDialog> createState() => _MatiereDialogState();
}

class _MatiereDialogState extends State<_MatiereDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nom;
  late final TextEditingController _seuil;

  @override
  void initState() {
    super.initState();
    _nom = TextEditingController(text: widget.matiere?.nom ?? '');
    _seuil = TextEditingController(
      text: '${widget.matiere?.seuilAbsences ?? 3}',
    );
  }

  @override
  void dispose() {
    _nom.dispose();
    _seuil.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.matiere == null ? 'Nouvelle matière' : 'Modifier la matière'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nom,
                decoration: const InputDecoration(
                  labelText: 'Nom de la matière',
                  hintText: 'Ex. Développement mobile',
                ),
                validator: requiredText,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _seuil,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Seuil d’absences',
                  helperText: 'Nombre d’absences déclenchant une alerte',
                ),
                validator: (value) {
                  final parsed = int.tryParse(value ?? '');
                  if (parsed == null || parsed < 1) {
                    return 'Entrez un nombre supérieur à 0';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _MatiereInput(
                _nom.text.trim(),
                int.parse(_seuil.text.trim()),
              ),
            );
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
