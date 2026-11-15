import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/people.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';

class TeachersPage extends StatefulWidget {
  const TeachersPage({super.key});

  @override
  State<TeachersPage> createState() => _TeachersPageState();
}

class _TeachersPageState extends State<TeachersPage> {
  late Future<List<Enseignant>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = SchoolService.enseignants();
  }

  Future<void> _create() async {
    final input = await showDialog<_TeacherInput>(
      context: context,
      builder: (_) => const _TeacherDialog(),
    );
    if (input == null) return;
    try {
      await SchoolService.createEnseignant(
        nom: input.nom,
        prenom: input.prenom,
        email: input.email,
        password: input.password,
      );
      if (mounted) {
        setState(_reload);
        showSuccess(context, 'Enseignant et compte créés.');
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _edit(Enseignant enseignant) async {
    final input = await showDialog<_NameInput>(
      context: context,
      builder: (_) => _NameDialog(
        title: 'Modifier l’enseignant',
        prenom: enseignant.profile?.prenom ?? '',
        nom: enseignant.profile?.nom ?? '',
      ),
    );
    if (input == null) return;
    try {
      await SchoolService.updateEnseignant(
        enseignant: enseignant,
        nom: input.nom,
        prenom: input.prenom,
      );
      if (mounted) {
        setState(_reload);
        showSuccess(context, 'Enseignant modifié.');
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _delete(Enseignant enseignant) async {
    final ok = await confirmDialog(
      context,
      title: 'Supprimer la fiche enseignant',
      message: 'La fiche de ${enseignant.name} sera supprimée. '
          'Le compte de connexion Supabase reste actif. '
          'Cette action échoue si des affectations existent.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!ok) return;
    try {
      await SchoolService.deleteEnseignant(enseignant);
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
          title: 'Enseignants',
          subtitle: 'Comptes et fiches des enseignants.',
          icon: Icons.co_present_outlined,
          action: FilledButton.icon(
            onPressed: _create,
            icon: const Icon(Icons.person_add_alt_1_outlined),
            label: const Text('Ajouter'),
          ),
        ),
        AsyncView<List<Enseignant>>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (items) {
            if (items.isEmpty) {
              return EmptyState(
                icon: Icons.co_present_outlined,
                message: 'Aucun enseignant enregistré.',
                action: FilledButton(
                  onPressed: _create,
                  child: const Text('Créer un compte enseignant'),
                ),
              );
            }
            return Column(
              children: items.map((enseignant) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    child: Row(
                      children: [
                        ProfileAvatar(
                          profile: enseignant.profile,
                          radius: 24,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                enseignant.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                enseignant.email,
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: softColor(AppTheme.primary),
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: const Text(
                            'Enseignant',
                            style: TextStyle(
                              color: AppTheme.primary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (value) {
                            if (value == 'edit') _edit(enseignant);
                            if (value == 'delete') _delete(enseignant);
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

class _TeacherInput {
  const _TeacherInput(this.nom, this.prenom, this.email, this.password);

  final String nom;
  final String prenom;
  final String email;
  final String password;
}

class _NameInput {
  const _NameInput(this.nom, this.prenom);

  final String nom;
  final String prenom;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.prenom,
    required this.nom,
  });

  final String title;
  final String prenom;
  final String nom;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _prenom;
  late final TextEditingController _nom;

  @override
  void initState() {
    super.initState();
    _prenom = TextEditingController(text: widget.prenom);
    _nom = TextEditingController(text: widget.nom);
  }

  @override
  void dispose() {
    _prenom.dispose();
    _nom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _prenom,
                decoration: const InputDecoration(labelText: 'Prénom'),
                validator: requiredText,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nom,
                decoration: const InputDecoration(labelText: 'Nom'),
                validator: requiredText,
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
              _NameInput(_nom.text.trim(), _prenom.text.trim()),
            );
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}

class _TeacherDialog extends StatefulWidget {
  const _TeacherDialog();

  @override
  State<_TeacherDialog> createState() => _TeacherDialogState();
}

class _TeacherDialogState extends State<_TeacherDialog> {
  final _formKey = GlobalKey<FormState>();
  final _prenom = TextEditingController();
  final _nom = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _prenom.dispose();
    _nom.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouvel enseignant'),
      content: SizedBox(
        width: 430,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _prenom,
                  decoration: const InputDecoration(labelText: 'Prénom'),
                  validator: requiredText,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nom,
                  decoration: const InputDecoration(labelText: 'Nom'),
                  validator: requiredText,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Adresse email'),
                  validator: emailValidator,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: 'Mot de passe initial',
                    helperText: '6 caractères minimum',
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: passwordValidator,
                ),
              ],
            ),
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
              _TeacherInput(
                _nom.text.trim(),
                _prenom.text.trim(),
                _email.text.trim(),
                _password.text,
              ),
            );
          },
          child: const Text('Créer le compte'),
        ),
      ],
    );
  }
}
