import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/academic.dart';
import '../../models/people.dart';
import '../../services/schedule_service.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';

class TimetablePage extends StatefulWidget {
  const TimetablePage({super.key});

  @override
  State<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends State<TimetablePage> {
  _TimetableOptions? _options;
  bool _loadingOptions = true;
  Object? _optionsError;
  Semestre? _semester;
  Classe? _classe;
  Future<_TimetableData>? _dataFuture;

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  Future<void> _loadOptions() async {
    setState(() {
      _loadingOptions = true;
      _optionsError = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        SchoolService.semesters(),
        SchoolService.classes(),
      ]);
      final semesters = results[0] as List<Semestre>;
      final classes = results[1] as List<Classe>;
      if (!mounted) return;
      final active = semesters.where((s) => s.isActive).toList();
      setState(() {
        _options = _TimetableOptions(semesters, classes);
        _semester = active.isNotEmpty
            ? active.first
            : (semesters.isEmpty ? null : semesters.first);
        _classe = classes.isEmpty ? null : classes.first;
        _loadingOptions = false;
        _dataFuture = _loadData();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingOptions = false;
        _optionsError = error;
      });
    }
  }

  Future<_TimetableData>? _loadData() {
    final semester = _semester;
    final classe = _classe;
    if (semester == null || classe == null) return null;
    return _fetchData(semester, classe);
  }

  Future<_TimetableData> _fetchData(
    Semestre semester,
    Classe classe,
  ) async {
    final results = await Future.wait<dynamic>([
      ScheduleService.creneauxForClasse(classe.id, semester.id),
      SchoolService.affectations(
        semestreId: semester.id,
        classeId: classe.id,
      ),
      ScheduleService.sessionCountForClasse(classe.id, semester.id),
    ]);
    return _TimetableData(
      creneaux: results[0] as List<Creneau>,
      assignments: results[1] as List<Affectation>,
      sessionCount: results[2] as int,
    );
  }

  void _reloadData() {
    final semester = _semester;
    final classe = _classe;
    if (semester == null || classe == null) return;
    setState(() {
      _dataFuture = _fetchData(semester, classe);
    });
  }

  Future<void> _addCreneau(_TimetableData data) async {
    final assignments = data.assignments.where((a) => a.active).toList();
    if (assignments.isEmpty) {
      showError(
        context,
        Exception(
          'Aucune affectation active pour cette classe. '
          'Créez une affectation enseignant-classe-matière.',
        ),
      );
      return;
    }
    final input = await showDialog<_CreneauInput>(
      context: context,
      builder: (_) => _CreneauDialog(assignments: assignments),
    );
    if (input == null) return;
    try {
      final count = await ScheduleService.createCreneau(
        affectation: input.assignment,
        jourSemaine: input.jour,
        heureDebut: input.debut,
        heureFin: input.fin,
      );
      if (mounted) {
        _reloadData();
        showSuccess(
          context,
          'Créneau ajouté · $count séance(s) générée(s) sur le semestre.',
        );
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _toggleCreneau(Creneau creneau) async {
    try {
      await ScheduleService.setCreneauActive(creneau.id, !creneau.active);
      _reloadData();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _deleteCreneau(Creneau creneau) async {
    final ok = await confirmDialog(
      context,
      title: 'Supprimer le créneau',
      message: 'Supprimer ce créneau ? Les séances déjà générées doivent '
          'rester conservées. Si des séances existent, la suppression sera '
          'refusée : désactivez plutôt le créneau.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ScheduleService.deleteCreneau(creneau.id);
      _reloadData();
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> _regenerate() async {
    final semester = _semester;
    final classe = _classe;
    if (semester == null || classe == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Régénérer les séances',
      message: 'Toutes les séances manquantes de ${classe.nom} seront créées '
          'pour le semestre. Les séances existantes ne sont pas supprimées.',
      confirmLabel: 'Régénérer',
    );
    if (!ok) return;
    try {
      final count =
          await ScheduleService.regenerateForClasse(classe.id, semester.id);
      _reloadData();
      if (mounted) {
        showSuccess(context, '$count séance(s) vérifiée(s)/créée(s).');
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  void _showSessions() {
    final semester = _semester;
    final classe = _classe;
    if (semester == null || classe == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SessionsSheet(
        classe: classe,
        semester: semester,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      onRefresh: () async {
        await _loadOptions();
      },
      children: [
        PageHeader(
          title: 'Emploi du temps',
          subtitle: 'Créez les créneaux : les séances sont générées '
              'automatiquement pour tout le semestre.',
          icon: Icons.calendar_month_outlined,
          action: IconButton(
            tooltip: 'Actualiser',
            onPressed: _loadOptions,
            icon: const Icon(Icons.refresh),
          ),
        ),
        if (_loadingOptions)
          const LoadingState()
        else if (_optionsError != null)
          ErrorState(
            message: errorMessage(_optionsError!),
            onRetry: _loadOptions,
          )
        else if (_options == null)
          const EmptyState(message: 'Aucune donnée.')
        else
          _buildBody(_options!),
      ],
    );
  }

  Widget _buildBody(_TimetableOptions options) {
    if (options.semesters.isEmpty) {
      return const EmptyState(
        icon: Icons.event_note_outlined,
        message: 'Créez d’abord un semestre.',
      );
    }
    if (options.classes.isEmpty) {
      return const EmptyState(
        icon: Icons.groups_outlined,
        message: 'Créez d’abord une classe.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 270,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Semestre',
                  prefixIcon: Icon(Icons.event_note_outlined),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _semester?.id,
                    items: options.semesters
                        .map(
                          (semester) => DropdownMenuItem(
                            value: semester.id,
                            child: Text(semester.libelle),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      final selected = options.semesters
                          .where((s) => s.id == value)
                          .toList();
                      if (selected.isEmpty) return;
                      setState(() {
                        _semester = selected.first;
                        _dataFuture = _loadData();
                      });
                    },
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 230,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Classe',
                  prefixIcon: Icon(Icons.groups_outlined),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _classe?.id,
                    items: options.classes
                        .map(
                          (classe) => DropdownMenuItem(
                            value: classe.id,
                            child: Text(classe.nom),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      final selected = options.classes
                          .where((c) => c.id == value)
                          .toList();
                      if (selected.isEmpty) return;
                      setState(() {
                        _classe = selected.first;
                        _dataFuture = _loadData();
                      });
                    },
                  ),
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: _dataFuture == null
                  ? null
                  : () async {
                      final data = await _dataFuture!;
                      if (mounted) _addCreneau(data);
                    },
              icon: const Icon(Icons.add),
              label: const Text('Créneau'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_dataFuture == null)
          const EmptyState(message: 'Sélectionnez un semestre et une classe.')
        else
          AsyncView<_TimetableData>(
            future: _dataFuture!,
            onRetry: _reloadData,
            builder: (data) => _buildTimetable(data),
          ),
      ],
    );
  }

  Widget _buildTimetable(_TimetableData data) {
    final grouped = <int, List<Creneau>>{};
    for (final slot in data.creneaux) {
      grouped.putIfAbsent(slot.jourSemaine, () => []).add(slot);
    }
    final activeAssignments =
        data.assignments.where((a) => a.active).length;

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
                  Icons.event_available_outlined,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${data.sessionCount} séance(s) générée(s)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${data.creneaux.length} créneau(x) · '
                      '$activeAssignments affectation(s) active(s)',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: _showSessions,
                icon: const Icon(Icons.list_alt_outlined, size: 18),
                label: const Text('Voir les séances'),
              ),
              const SizedBox(width: 4),
              OutlinedButton.icon(
                onPressed: _regenerate,
                icon: const Icon(Icons.autorenew, size: 18),
                label: const Text('Régénérer'),
              ),
            ],
          ),
        ),
        if (activeAssignments == 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_outlined,
                      color: Colors.orange.shade800, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Aucune affectation active pour cette classe. '
                      'Créez une affectation dans l’onglet « Affectations ».',
                      style: TextStyle(
                        color: Colors.orange.shade900,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        if (data.creneaux.isEmpty)
          const EmptyState(
            icon: Icons.calendar_today_outlined,
            message: 'Aucun créneau dans l’emploi du temps de cette classe.',
          )
        else
          ...kWeekdays.keys.map((day) {
            final slots = grouped[day];
            if (slots == null || slots.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(kWeekdays[day]!),
                ...slots.map(
                  (slot) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      child: Row(
                        children: [
                          Container(
                            width: 82,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: softColor(
                                slot.active ? AppTheme.primary : Colors.grey,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              slot.horaireLabel,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: slot.active
                                    ? AppTheme.primary
                                    : Colors.grey.shade600,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  slot.affectation?.matiereName ?? 'Matière',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  slot.affectation?.enseignantName ??
                                      'Enseignant',
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!slot.active)
                            const StatusChip(
                              status: kSemestrePrepare,
                              label: 'Inactif',
                            ),
                          PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'toggle') _toggleCreneau(slot);
                              if (value == 'delete') _deleteCreneau(slot);
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'toggle',
                                child: Text(
                                  slot.active ? 'Désactiver' : 'Activer',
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
          }),
      ],
    );
  }
}

class _TimetableOptions {
  const _TimetableOptions(this.semesters, this.classes);

  final List<Semestre> semesters;
  final List<Classe> classes;
}

class _TimetableData {
  const _TimetableData({
    required this.creneaux,
    required this.assignments,
    required this.sessionCount,
  });

  final List<Creneau> creneaux;
  final List<Affectation> assignments;
  final int sessionCount;
}

class _CreneauInput {
  const _CreneauInput({
    required this.assignment,
    required this.jour,
    required this.debut,
    required this.fin,
  });

  final Affectation assignment;
  final int jour;
  final String debut;
  final String fin;
}

class _CreneauDialog extends StatefulWidget {
  const _CreneauDialog({required this.assignments});

  final List<Affectation> assignments;

  @override
  State<_CreneauDialog> createState() => _CreneauDialogState();
}

class _CreneauDialogState extends State<_CreneauDialog> {
  late Affectation _assignment;
  int _jour = 1;
  TimeOfDay _debut = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _fin = const TimeOfDay(hour: 10, minute: 0);

  @override
  void initState() {
    super.initState();
    _assignment = widget.assignments.first;
  }

  Future<void> _pickTime({required bool start}) async {
    final value = await showTimePicker(
      context: context,
      initialTime: start ? _debut : _fin,
      helpText: start ? 'Heure de début' : 'Heure de fin',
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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouveau créneau'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                key: ValueKey(_assignment.id),
                initialValue: _assignment.id,
                decoration: const InputDecoration(
                  labelText: 'Affectation (matière · enseignant)',
                ),
                items: widget.assignments
                    .map(
                      (assignment) => DropdownMenuItem(
                        value: assignment.id,
                        child: Text(
                          '${assignment.matiereName} · ${assignment.enseignantName}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  final selected = widget.assignments
                      .where((a) => a.id == value)
                      .toList();
                  if (selected.isNotEmpty) {
                    setState(() => _assignment = selected.first);
                  }
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                key: ValueKey('jour-$_jour'),
                initialValue: _jour,
                decoration: const InputDecoration(labelText: 'Jour'),
                items: kWeekdays.entries
                    .map(
                      (entry) => DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _jour = value);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickTime(start: true),
                      borderRadius: BorderRadius.circular(14),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Début',
                          suffixIcon: Icon(Icons.schedule),
                        ),
                        child: Text(_debut.format(context)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickTime(start: false),
                      borderRadius: BorderRadius.circular(14),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Fin',
                          suffixIcon: Icon(Icons.schedule),
                        ),
                        child: Text(_fin.format(context)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Les séances de ce créneau seront générées pour toutes les '
                'dates du semestre correspondant à ce jour.',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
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
            Navigator.pop(
              context,
              _CreneauInput(
                assignment: _assignment,
                jour: _jour,
                debut: dbTime(_debut),
                fin: dbTime(_fin),
              ),
            );
          },
          child: const Text('Créer le créneau'),
        ),
      ],
    );
  }
}

class _SessionsSheet extends StatefulWidget {
  const _SessionsSheet({required this.classe, required this.semester});

  final Classe classe;
  final Semestre semester;

  @override
  State<_SessionsSheet> createState() => _SessionsSheetState();
}

class _SessionsSheetState extends State<_SessionsSheet> {
  late final Future<List<Seance>> _future = ScheduleService.seancesForClasse(
    widget.classe.id,
    semestreId: widget.semester.id,
  );

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.4,
      maxChildSize: 0.96,
      builder: (context, controller) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Séances · ${widget.classe.nom}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Text(
                    widget.semester.libelle,
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: FutureBuilder<List<Seance>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const LoadingState();
                  }
                  if (snapshot.hasError) {
                    return ErrorState(
                      message: errorMessage(snapshot.error!),
                    );
                  }
                  final items = snapshot.data ?? const [];
                  if (items.isEmpty) {
                    return const EmptyState(
                      message: 'Aucune séance générée pour le moment.',
                    );
                  }
                  final grouped = <String, List<Seance>>{};
                  for (final seance in items) {
                    final key = dbDate(seance.dateSeance);
                    grouped.putIfAbsent(key, () => []).add(seance);
                  }
                  final keys = grouped.keys.toList()..sort();
                  return ListView.builder(
                    controller: controller,
                    padding: const EdgeInsets.all(16),
                    itemCount: keys.length,
                    itemBuilder: (context, index) {
                      final key = keys[index];
                      final seances = grouped[key]!;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SectionTitle(
                            formatDateWithWeekday(seances.first.dateSeance),
                          ),
                          ...seances.map(
                            (seance) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: SeanceTile(seance: seance),
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
