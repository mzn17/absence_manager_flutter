import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/academic.dart';
import '../../models/people.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';

class AssignmentsPage extends StatefulWidget {
  const AssignmentsPage({super.key});

  @override
  State<AssignmentsPage> createState() => _AssignmentsPageState();
}

class _AssignmentsPageState extends State<AssignmentsPage> {
  late Future<_AssignmentsData> _future;
  String? _semesterFilter;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = _load();
  }

  Future<_AssignmentsData> _load() async {
    final results = await Future.wait<dynamic>([
      SchoolService.affectations(),
      SchoolService.semesters(),
      SchoolService.enseignants(),
      SchoolService.classes(),
      SchoolService.matieres(),
    ]);
    return _AssignmentsData(
      assignments: results[0] as List<Affectation>,
      semesters: results[1] as List<Semestre>,
      teachers: results[2] as List<Enseignant>,
      classes: results[3] as List<Classe>,
      subjects: results[4] as List<Matiere>,
    );
  }

  Future<void> _create(_AssignmentsData data) async {
    if (data.semesters.isEmpty ||
        data.teachers.isEmpty ||
        data.classes.isEmpty ||
        data.subjects.isEmpty) {
      showError(
        context,
        Exception(
          'Créez d’abord un semestre, un enseignant, une classe et une matière.',
        ),
      );
      return;
    }
    final input = await showDialog<_AssignmentInput>(
      context: context,
      builder: (_) => _AssignmentDialog(data: data),
    );
    if (input == null) return;
    try {
      await SchoolService.createAffectation(
        semestreId: input.semestreId,
        enseignantId: input.enseignantId,
        classeId: input.classeId,
        matiereId: input.matiereId,
      );
      if (mounted) {
        setState(_reload);
        showSuccess(context, 'Affectation créée.');
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _toggle(Affectation affectation) async {
    try {
      await SchoolService.toggleAffectation(
        affectation.id,
        !affectation.active,
      );
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _delete(Affectation affectation) async {
    final ok = await confirmDialog(
      context,
      title: 'Supprimer l’affectation',
      message: 'Supprimer ${affectation.enseignantName} · '
          '${affectation.classeName} · ${affectation.matiereName} ? '
          'Cette action échoue si des créneaux existent.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!ok) return;
    try {
      await SchoolService.deleteAffectation(affectation.id);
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
        const PageHeader(
          title: 'Affectations',
          subtitle: 'Reliez chaque enseignant à une classe et une matière.',
          icon: Icons.assignment_ind_outlined,
        ),
        AsyncView<_AssignmentsData>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (data) {
            final filtered = _semesterFilter == null
                ? data.assignments
                : data.assignments
                    .where((a) => a.semestreId == _semesterFilter)
                    .toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Semestre',
                          prefixIcon: Icon(Icons.event_note_outlined),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String?>(
                            isExpanded: true,
                            value: _semesterFilter,
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Tous les semestres'),
                              ),
                              ...data.semesters.map(
                                (semester) => DropdownMenuItem<String?>(
                                  value: semester.id,
                                  child: Text(
                                    '${semester.libelle} · ${semester.anneeUniversitaire}',
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (value) =>
                                setState(() => _semesterFilter = value),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: () => _create(data),
                      icon: const Icon(Icons.add),
                      label: const Text('Affecter'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (filtered.isEmpty)
                  EmptyState(
                    icon: Icons.assignment_ind_outlined,
                    message: data.assignments.isEmpty
                        ? 'Aucune affectation enregistrée.'
                        : 'Aucune affectation pour ce semestre.',
                    action: FilledButton(
                      onPressed: () => _create(data),
                      child: const Text('Créer une affectation'),
                    ),
                  )
                else
                  ...filtered.map(
                    (affectation) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: softColor(
                                  affectation.active
                                      ? AppTheme.primary
                                      : Colors.grey,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.link,
                                color: affectation.active
                                    ? AppTheme.primary
                                    : Colors.grey,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${affectation.enseignantName} · '
                                    '${affectation.matiereName}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${affectation.classeName} · '
                                    '${affectation.semestre?.libelle ?? 'Semestre'}',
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
                                color: softColor(
                                  affectation.active
                                      ? const Color(0xFF15803D)
                                      : Colors.grey,
                                ),
                                borderRadius: BorderRadius.circular(100),
                              ),
                              child: Text(
                                affectation.active ? 'Active' : 'Inactive',
                                style: TextStyle(
                                  color: affectation.active
                                      ? const Color(0xFF15803D)
                                      : Colors.grey.shade700,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'toggle') _toggle(affectation);
                                if (value == 'delete') _delete(affectation);
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'toggle',
                                  child: Text(
                                    affectation.active
                                        ? 'Désactiver'
                                        : 'Activer',
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Supprimer'),
                                ),
                              ],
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
}

class _AssignmentsData {
  const _AssignmentsData({
    required this.assignments,
    required this.semesters,
    required this.teachers,
    required this.classes,
    required this.subjects,
  });

  final List<Affectation> assignments;
  final List<Semestre> semesters;
  final List<Enseignant> teachers;
  final List<Classe> classes;
  final List<Matiere> subjects;
}

class _AssignmentInput {
  const _AssignmentInput({
    required this.semestreId,
    required this.enseignantId,
    required this.classeId,
    required this.matiereId,
  });

  final String semestreId;
  final String enseignantId;
  final String classeId;
  final String matiereId;
}

class _AssignmentDialog extends StatefulWidget {
  const _AssignmentDialog({required this.data});

  final _AssignmentsData data;

  @override
  State<_AssignmentDialog> createState() => _AssignmentDialogState();
}

class _AssignmentDialogState extends State<_AssignmentDialog> {
  String? _semestreId;
  String? _enseignantId;
  String? _classeId;
  String? _matiereId;

  @override
  void initState() {
    super.initState();
    final data = widget.data;
    final activeSemesters =
        data.semesters.where((s) => s.isActive).toList();
    _semestreId = activeSemesters.isNotEmpty
        ? activeSemesters.first.id
        : (data.semesters.isEmpty ? null : data.semesters.first.id);
    _enseignantId = data.teachers.isEmpty ? null : data.teachers.first.id;
    _classeId = data.classes.isEmpty ? null : data.classes.first.id;
    _matiereId = data.subjects.isEmpty ? null : data.subjects.first.id;
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    return AlertDialog(
      title: const Text('Nouvelle affectation'),
      content: SizedBox(
        width: 450,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                key: ValueKey('sem-$_semestreId'),
                initialValue: _semestreId,
                decoration: const InputDecoration(labelText: 'Semestre'),
                items: data.semesters
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.id,
                        child: Text(
                          '${item.libelle} · ${item.anneeUniversitaire}',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _semestreId = value),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey('ens-$_enseignantId'),
                initialValue: _enseignantId,
                decoration: const InputDecoration(labelText: 'Enseignant'),
                items: data.teachers
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.id,
                        child: Text(item.name),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _enseignantId = value),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey('cls-$_classeId'),
                initialValue: _classeId,
                decoration: const InputDecoration(labelText: 'Classe'),
                items: data.classes
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.id,
                        child: Text(item.displayName),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _classeId = value),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey('mat-$_matiereId'),
                initialValue: _matiereId,
                decoration: const InputDecoration(labelText: 'Matière'),
                items: data.subjects
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.id,
                        child: Text(item.nom),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _matiereId = value),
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
            if (_semestreId == null ||
                _enseignantId == null ||
                _classeId == null ||
                _matiereId == null) {
              return;
            }
            Navigator.pop(
              context,
              _AssignmentInput(
                semestreId: _semestreId!,
                enseignantId: _enseignantId!,
                classeId: _classeId!,
                matiereId: _matiereId!,
              ),
            );
          },
          child: const Text('Affecter'),
        ),
      ],
    );
  }
}
