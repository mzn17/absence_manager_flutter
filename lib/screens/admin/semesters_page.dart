import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/academic.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';

class SemestersPage extends StatefulWidget {
  const SemestersPage({super.key});

  @override
  State<SemestersPage> createState() => _SemestersPageState();
}

class _SemestersPageState extends State<SemestersPage> {
  late Future<List<Semestre>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = SchoolService.semesters();
  }

  Future<void> _openForm([Semestre? semester]) async {
    final input = await showDialog<_SemesterInput>(
      context: context,
      builder: (_) => _SemesterDialog(semester: semester),
    );
    if (input == null) return;
    try {
      await SchoolService.saveSemester(
        id: semester?.id,
        libelle: input.libelle,
        anneeUniversitaire: input.annee,
        dateDebut: input.debut,
        dateFin: input.fin,
      );
      if (mounted) {
        setState(_reload);
        showSuccess(context, semester == null ? 'Semestre créé.' : 'Semestre modifié.');
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _setStatus(Semestre semester, String status) async {
    final ok = await confirmDialog(
      context,
      title: status == kSemestreActif ? 'Activer le semestre' : 'Clôturer le semestre',
      message: status == kSemestreActif
          ? 'Le semestre « ${semester.libelle} » deviendra le semestre actif. '
              'Les autres semestres actifs seront remis en préparation.'
          : 'Le semestre « ${semester.libelle} » sera clôturé. '
              'Les séances et présences restent conservées.',
      confirmLabel: status == kSemestreActif ? 'Activer' : 'Clôturer',
    );
    if (!ok) return;
    try {
      await SchoolService.setSemesterStatus(semester.id, status);
      if (mounted) setState(_reload);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _delete(Semestre semester) async {
    final ok = await confirmDialog(
      context,
      title: 'Supprimer le semestre',
      message: 'Supprimer « ${semester.libelle} » ? Cette action échouera '
          'si des affectations existent. Préférez la clôture.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!ok) return;
    try {
      await SchoolService.deleteSemester(semester.id);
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
          title: 'Semestres',
          subtitle: 'Créez, activez et clôturez les périodes pédagogiques.',
          icon: Icons.event_note_outlined,
          action: FilledButton.icon(
            onPressed: () => _openForm(),
            icon: const Icon(Icons.add),
            label: const Text('Nouveau'),
          ),
        ),
        AsyncView<List<Semestre>>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (items) {
            if (items.isEmpty) {
              return EmptyState(
                icon: Icons.event_note_outlined,
                message: 'Aucun semestre enregistré.',
                action: FilledButton(
                  onPressed: () => _openForm(),
                  child: const Text('Créer un semestre'),
                ),
              );
            }
            return Column(
              children: items.map((semester) {
                final color = statusColor(semester.statut);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: softColor(color),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.event_available_outlined,
                            color: color,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                semester.libelle,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${semester.anneeUniversitaire} · '
                                '${semester.periodLabel}',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        StatusChip(status: semester.statut),
                        PopupMenuButton<String>(
                          tooltip: 'Actions',
                          onSelected: (value) {
                            switch (value) {
                              case 'edit':
                                _openForm(semester);
                                break;
                              case 'activate':
                                _setStatus(semester, kSemestreActif);
                                break;
                              case 'close':
                                _setStatus(semester, kSemestreCloture);
                                break;
                              case 'delete':
                                _delete(semester);
                                break;
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Modifier'),
                            ),
                            if (semester.statut != kSemestreActif)
                              const PopupMenuItem(
                                value: 'activate',
                                child: Text('Activer'),
                              ),
                            if (semester.statut != kSemestreCloture)
                              const PopupMenuItem(
                                value: 'close',
                                child: Text('Clôturer'),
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
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

class _SemesterInput {
  const _SemesterInput(this.libelle, this.annee, this.debut, this.fin);

  final String libelle;
  final String annee;
  final DateTime debut;
  final DateTime fin;
}

class _SemesterDialog extends StatefulWidget {
  const _SemesterDialog({this.semester});

  final Semestre? semester;

  @override
  State<_SemesterDialog> createState() => _SemesterDialogState();
}

class _SemesterDialogState extends State<_SemesterDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _libelle;
  late final TextEditingController _annee;
  late DateTime _debut;
  late DateTime _fin;

  @override
  void initState() {
    super.initState();
    final semester = widget.semester;
    _libelle = TextEditingController(text: semester?.libelle ?? 'Semestre 1');
    _annee = TextEditingController(
      text: semester?.anneeUniversitaire ?? '2025-2026',
    );
    _debut = semester?.dateDebut ?? DateTime.now();
    _fin = semester?.dateFin ??
        DateTime.now().add(const Duration(days: 120));
  }

  @override
  void dispose() {
    _libelle.dispose();
    _annee.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool start}) async {
    final value = await showDatePicker(
      context: context,
      initialDate: start ? _debut : _fin,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: start ? 'Date de début' : 'Date de fin',
    );
    if (value == null) return;
    setState(() {
      if (start) {
        _debut = value;
      } else {
        _fin = value;
      }
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (!_fin.isAfter(_debut)) {
      showError(context, Exception('La date de fin doit être après la date de début.'));
      return;
    }
    Navigator.pop(
      context,
      _SemesterInput(
        _libelle.text.trim(),
        _annee.text.trim(),
        _debut,
        _fin,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.semester == null ? 'Nouveau semestre' : 'Modifier le semestre'),
      content: SizedBox(
        width: 430,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _libelle,
                  decoration: const InputDecoration(labelText: 'Libellé'),
                  validator: requiredText,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _annee,
                  decoration: const InputDecoration(
                    labelText: 'Année universitaire',
                    hintText: '2025-2026',
                  ),
                  validator: requiredText,
                ),
                const SizedBox(height: 12),
                _DateField(
                  label: 'Date de début',
                  date: _debut,
                  onTap: () => _pickDate(start: true),
                ),
                const SizedBox(height: 12),
                _DateField(
                  label: 'Date de fin',
                  date: _fin,
                  onTap: () => _pickDate(start: false),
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
        FilledButton(onPressed: _submit, child: const Text('Enregistrer')),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today_outlined),
        ),
        child: Text(formatDate(date)),
      ),
    );
  }
}
