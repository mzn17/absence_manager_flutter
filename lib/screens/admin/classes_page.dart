import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/people.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';

class ClassesPage extends StatefulWidget {
  const ClassesPage({super.key});

  @override
  State<ClassesPage> createState() => _ClassesPageState();
}

class _ClassesPageState extends State<ClassesPage> {
  late Future<List<Classe>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = SchoolService.classes();
  }

  Future<void> _openForm([Classe? classe]) async {
    final input = await showDialog<_ClasseInput>(
      context: context,
      builder: (_) => _ClasseDialog(classe: classe),
    );
    if (input == null) return;
    try {
      await SchoolService.saveClasse(
        id: classe?.id,
        nom: input.nom,
        niveau: input.niveau,
      );
      if (mounted) {
        setState(_reload);
        showSuccess(context, classe == null ? 'Classe créée.' : 'Classe modifiée.');
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _delete(Classe classe) async {
    final ok = await confirmDialog(
      context,
      title: 'Supprimer la classe',
      message: 'Supprimer « ${classe.nom} » ? Les étudiants devront être '
          'réaffectés. Cette action échouera si la classe est utilisée.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!ok) return;
    try {
      await SchoolService.deleteClasse(classe.id);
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
          title: 'Classes',
          subtitle: 'Créez les groupes d’étudiants de l’établissement.',
          icon: Icons.groups_outlined,
          action: FilledButton.icon(
            onPressed: () => _openForm(),
            icon: const Icon(Icons.add),
            label: const Text('Nouvelle'),
          ),
        ),
        AsyncView<List<Classe>>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (items) {
            if (items.isEmpty) {
              return EmptyState(
                icon: Icons.groups_outlined,
                message: 'Aucune classe enregistrée.',
                action: FilledButton(
                  onPressed: () => _openForm(),
                  child: const Text('Créer une classe'),
                ),
              );
            }
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: items.map((classe) {
                return SizedBox(
                  width: 330,
                  child: AppCard(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: softColor(AppTheme.primary),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.groups_outlined,
                            color: AppTheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                classe.nom,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                classe.niveau.isEmpty
                                    ? 'Niveau non précisé'
                                    : classe.niveau,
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
                            if (value == 'edit') _openForm(classe);
                            if (value == 'delete') _delete(classe);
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

class _ClasseInput {
  const _ClasseInput(this.nom, this.niveau);

  final String nom;
  final String niveau;
}

class _ClasseDialog extends StatefulWidget {
  const _ClasseDialog({this.classe});

  final Classe? classe;

  @override
  State<_ClasseDialog> createState() => _ClasseDialogState();
}

class _ClasseDialogState extends State<_ClasseDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nom;
  late final TextEditingController _niveau;

  @override
  void initState() {
    super.initState();
    _nom = TextEditingController(text: widget.classe?.nom ?? '');
    _niveau = TextEditingController(text: widget.classe?.niveau ?? '');
  }

  @override
  void dispose() {
    _nom.dispose();
    _niveau.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.classe == null ? 'Nouvelle classe' : 'Modifier la classe'),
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
                  labelText: 'Nom de la classe',
                  hintText: 'Ex. GL3-A',
                ),
                validator: requiredText,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _niveau,
                decoration: const InputDecoration(
                  labelText: 'Niveau',
                  hintText: 'Ex. Licence 3',
                ),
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
              _ClasseInput(_nom.text.trim(), _niveau.text.trim()),
            );
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
