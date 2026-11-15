import 'package:flutter/material.dart';

import '../../core/utils.dart';
import '../../models/people.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';

class StudentsPage extends StatefulWidget {
  const StudentsPage({super.key});

  @override
  State<StudentsPage> createState() => _StudentsPageState();
}

class _StudentsPageState extends State<StudentsPage> {
  late Future<_StudentsData> _future;
  final _search = TextEditingController();
  String? _classeFilter;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    _future = _load();
  }

  Future<_StudentsData> _load() async {
    final results = await Future.wait<dynamic>([
      SchoolService.etudiants(),
      SchoolService.classes(),
    ]);
    return _StudentsData(
      results[0] as List<Etudiant>,
      results[1] as List<Classe>,
    );
  }

  Future<void> _create(List<Classe> classes) async {
    if (classes.isEmpty) {
      showError(
        context,
        Exception('Créez d’abord une classe avant d’inscrire des étudiants.'),
      );
      return;
    }
    final input = await showDialog<_StudentInput>(
      context: context,
      builder: (_) => _StudentDialog(classes: classes),
    );
    if (input == null) return;
    try {
      await SchoolService.createEtudiant(
        nom: input.nom,
        prenom: input.prenom,
        email: input.email,
        password: input.password,
        numeroEtudiant: input.numero,
        classeId: input.classeId,
      );
      if (mounted) {
        setState(_reload);
        showSuccess(context, 'Étudiant inscrit et compte créé.');
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _edit(Etudiant etudiant, List<Classe> classes) async {
    final input = await showDialog<_StudentInput>(
      context: context,
      builder: (_) => _StudentDialog(
        classes: classes,
        etudiant: etudiant,
      ),
    );
    if (input == null) return;
    try {
      await SchoolService.updateEtudiant(
        etudiant: etudiant,
        nom: input.nom,
        prenom: input.prenom,
        numeroEtudiant: input.numero,
        classeId: input.classeId,
      );
      if (mounted) {
        setState(_reload);
        showSuccess(context, 'Étudiant modifié.');
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _delete(Etudiant etudiant) async {
    final ok = await confirmDialog(
      context,
      title: 'Supprimer l’étudiant',
      message: 'Retirer ${etudiant.name} de la liste des étudiants ? '
          'Le compte de connexion Supabase reste actif.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!ok) return;
    try {
      await SchoolService.deleteEtudiant(etudiant);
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
          title: 'Étudiants',
          subtitle: 'Inscrivez les étudiants dans leur classe.',
          icon: Icons.school_outlined,
        ),
        AsyncView<_StudentsData>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (data) {
            final filtered = _filter(data.students);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _search,
                        decoration: const InputDecoration(
                          hintText: 'Rechercher un nom, email ou numéro…',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: () => _create(data.classes),
                      icon: const Icon(Icons.person_add_alt_1_outlined),
                      label: const Text('Inscrire'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Filtrer par classe',
                    prefixIcon: Icon(Icons.filter_alt_outlined),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String?>(
                      isExpanded: true,
                      value: _classeFilter,
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Toutes les classes'),
                        ),
                        ...data.classes.map(
                          (classe) => DropdownMenuItem<String?>(
                            value: classe.id,
                            child: Text(classe.displayName),
                          ),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => _classeFilter = value),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (data.students.isEmpty)
                  EmptyState(
                    icon: Icons.school_outlined,
                    message: 'Aucun étudiant inscrit.',
                    action: FilledButton(
                      onPressed: () => _create(data.classes),
                      child: const Text('Inscrire un étudiant'),
                    ),
                  )
                else if (filtered.isEmpty)
                  const EmptyState(
                    icon: Icons.search_off,
                    message: 'Aucun étudiant ne correspond à la recherche.',
                  )
                else
                  ...filtered.map(
                    (etudiant) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        child: Row(
                          children: [
                            ProfileAvatar(
                              profile: etudiant.profile,
                              radius: 24,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    etudiant.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${etudiant.numeroEtudiant} · '
                                    '${etudiant.classe?.displayName ?? 'Sans classe'}',
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  Text(
                                    etudiant.email,
                                    style: TextStyle(
                                      color: Colors.grey.shade500,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Modifier',
                              onPressed: () =>
                                  _edit(etudiant, data.classes),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'Supprimer',
                              onPressed: () => _delete(etudiant),
                              icon: Icon(
                                Icons.delete_outline,
                                color: Colors.red.shade400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  List<Etudiant> _filter(List<Etudiant> students) {
    final query = _search.text.trim().toLowerCase();
    return students.where((student) {
      if (_classeFilter != null && student.classeId != _classeFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      return student.name.toLowerCase().contains(query) ||
          student.email.toLowerCase().contains(query) ||
          student.numeroEtudiant.toLowerCase().contains(query);
    }).toList();
  }
}

class _StudentsData {
  const _StudentsData(this.students, this.classes);

  final List<Etudiant> students;
  final List<Classe> classes;
}

class _StudentInput {
  const _StudentInput({
    required this.nom,
    required this.prenom,
    required this.email,
    required this.password,
    required this.numero,
    required this.classeId,
  });

  final String nom;
  final String prenom;
  final String email;
  final String password;
  final String numero;
  final String classeId;
}

class _StudentDialog extends StatefulWidget {
  const _StudentDialog({required this.classes, this.etudiant});

  final List<Classe> classes;
  final Etudiant? etudiant;

  @override
  State<_StudentDialog> createState() => _StudentDialogState();
}

class _StudentDialogState extends State<_StudentDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _prenom;
  late final TextEditingController _nom;
  late final TextEditingController _email;
  late final TextEditingController _password;
  late final TextEditingController _numero;
  String? _classeId;
  bool _obscure = true;

  bool get _isEdit => widget.etudiant != null;

  @override
  void initState() {
    super.initState();
    final etudiant = widget.etudiant;
    _prenom = TextEditingController(text: etudiant?.profile?.prenom ?? '');
    _nom = TextEditingController(text: etudiant?.profile?.nom ?? '');
    _email = TextEditingController(text: etudiant?.email ?? '');
    _password = TextEditingController();
    _numero = TextEditingController(text: etudiant?.numeroEtudiant ?? '');
    _classeId = etudiant?.classeId ??
        (widget.classes.isNotEmpty ? widget.classes.first.id : null);
  }

  @override
  void dispose() {
    _prenom.dispose();
    _nom.dispose();
    _email.dispose();
    _password.dispose();
    _numero.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEdit ? 'Modifier l’étudiant' : 'Inscrire un étudiant'),
      content: SizedBox(
        width: 440,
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
                  readOnly: _isEdit,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Adresse email'),
                  validator: emailValidator,
                ),
                if (!_isEdit) ...[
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
                const SizedBox(height: 12),
                TextFormField(
                  controller: _numero,
                  decoration: const InputDecoration(
                    labelText: 'Numéro étudiant',
                  ),
                  validator: requiredText,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey(_classeId),
                  initialValue: _classeId,
                  decoration: const InputDecoration(labelText: 'Classe'),
                  items: widget.classes
                      .map(
                        (classe) => DropdownMenuItem(
                          value: classe.id,
                          child: Text(classe.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _classeId = value),
                  validator: (value) =>
                      value == null ? 'Sélectionnez une classe' : null,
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
            if (_classeId == null) return;
            Navigator.pop(
              context,
              _StudentInput(
                nom: _nom.text.trim(),
                prenom: _prenom.text.trim(),
                email: _email.text.trim(),
                password: _password.text,
                numero: _numero.text.trim(),
                classeId: _classeId!,
              ),
            );
          },
          child: Text(_isEdit ? 'Enregistrer' : 'Créer le compte'),
        ),
      ],
    );
  }
}
