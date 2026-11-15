import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/academic.dart';
import '../../models/attendance.dart';
import '../../models/people.dart';
import '../../services/attendance_service.dart';
import '../../services/justification_service.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';

class StudentAbsencesPage extends StatefulWidget {
  const StudentAbsencesPage({super.key, required this.etudiant});

  final Etudiant etudiant;

  @override
  State<StudentAbsencesPage> createState() => _StudentAbsencesPageState();
}

class _StudentAbsencesPageState extends State<StudentAbsencesPage> {
  late Future<_AbsencesData> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = _load();
  }

  Future<_AbsencesData> _load() async {
    final semester = await SchoolService.activeSemester();
    if (semester == null || widget.etudiant.classeId == null) {
      return const _AbsencesData(
        semester: null,
        situations: [],
        records: [],
      );
    }
    final results = await Future.wait<dynamic>([
      AttendanceService.situationsForStudent(widget.etudiant, semester),
      AttendanceService.absenceRecords(
        widget.etudiant.id,
        semestreId: semester.id,
      ),
    ]);
    return _AbsencesData(
      semester: semester,
      situations: results[0] as List<SubjectSituation>,
      records: results[1] as List<AbsenceRecord>,
    );
  }

  Future<void> _justify(AbsenceRecord record) async {
    final input = await showDialog<_JustificationInput>(
      context: context,
      builder: (_) => _JustificationDialog(record: record),
    );
    if (input == null) return;
    try {
      await JustificationService.submit(
        presenceId: record.presence.id,
        motif: input.motif,
        fileName: input.fileName,
        fileBytes: input.bytes,
      );
      if (mounted) {
        setState(_reload);
        showSuccess(context, 'Justificatif soumis.');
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
          title: 'Mes absences',
          subtitle: 'Votre situation par matière et votre historique.',
          icon: Icons.fact_check_outlined,
          action: IconButton(
            tooltip: 'Actualiser',
            onPressed: () => setState(_reload),
            icon: const Icon(Icons.refresh),
          ),
        ),
        AsyncView<_AbsencesData>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (data) {
            if (data.semester == null) {
              return EmptyState(
                icon: Icons.event_busy_outlined,
                message: widget.etudiant.classeId == null
                    ? 'Vous n’êtes inscrit dans aucune classe.'
                    : 'Aucun semestre actif.',
              );
            }
            final absences = data.situations.fold<int>(
              0,
              (sum, item) => sum + item.absences,
            );
            final justified = data.situations.fold<int>(
              0,
              (sum, item) => sum + item.justifiees,
            );
            final atThreshold =
                data.situations.where((item) => item.seuilAtteint).length;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Row(
                    children: [
                      const Icon(Icons.event_available_outlined),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${data.semester!.libelle} · '
                          '${widget.etudiant.classe?.nom ?? 'Ma classe'}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      StatusChip(status: data.semester!.statut),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 800 ? 4 : 2;
                    final width =
                        (constraints.maxWidth - (columns - 1) * 12) / columns;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: width,
                          child: StatCard(
                            label: 'Absences',
                            value: '$absences',
                            icon: Icons.person_off_outlined,
                            color: const Color(0xFFB91C1C),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: StatCard(
                            label: 'Justifiées',
                            value: '$justified',
                            icon: Icons.verified_outlined,
                            color: const Color(0xFF15803D),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: StatCard(
                            label: 'Non justifiées',
                            value: '${absences - justified}',
                            icon: Icons.report_gmailerrorred_outlined,
                            color: const Color(0xFFB45309),
                          ),
                        ),
                        SizedBox(
                          width: width,
                          child: StatCard(
                            label: 'Seuils atteints',
                            value: '$atThreshold',
                            icon: Icons.warning_amber_outlined,
                            color: atThreshold > 0
                                ? const Color(0xFFB91C1C)
                                : const Color(0xFF15803D),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                SectionTitle('Situation par matière'),
                if (data.situations.isEmpty)
                  const EmptyState(
                    icon: Icons.menu_book_outlined,
                    message: 'Aucune séance passée pour le moment.',
                  )
                else
                  ...data.situations.map(_buildSituation),
                SectionTitle('Historique des absences'),
                if (data.records.isEmpty)
                  const EmptyState(
                    icon: Icons.check_circle_outline,
                    message: 'Aucune absence enregistrée. 🎉',
                  )
                else
                  ...data.records.map(_buildAbsenceCard),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildSituation(SubjectSituation item) {
    final Color color;
    final String label;
    if (item.seuilAtteint) {
      color = const Color(0xFFB91C1C);
      label = 'Seuil atteint (${item.matiere.seuilAbsences})';
    } else if (item.procheSeuil) {
      color = const Color(0xFFB45309);
      label = 'Attention au seuil';
    } else {
      color = const Color(0xFF15803D);
      label = 'Situation normale';
    }
    final rate = item.totalSeances == 0
        ? 0.0
        : (item.absences / item.totalSeances).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.matiere.nom,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: softColor(color),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${item.absences} absence(s) / ${item.totalSeances} séance(s) · '
              '${item.justifiees} justifiée(s) · ${item.retards} retard(s) '
              'annoncé(s)',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: LinearProgressIndicator(
                value: rate,
                minHeight: 7,
                backgroundColor: const Color(0xFFF1F5F9),
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAbsenceCard(AbsenceRecord record) {
    final seance = record.presence.seance;
    final justificatif = record.justificatif;
    final status = justificatif?.statut;
    final canJustify =
        justificatif == null || status == kJustificatifRefuse;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: softColor(const Color(0xFFB91C1C)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.event_busy_outlined,
                    color: Color(0xFFB91C1C),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        seance?.matiereName ?? 'Matière',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${seance != null ? formatDateWithWeekday(seance.dateSeance) : '—'}'
                        ' · ${seance?.horaireLabel ?? ''}',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (status == null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      'Sans justificatif',
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else
                  StatusChip(status: status),
              ],
            ),
            if (justificatif != null) ...[
              const SizedBox(height: 8),
              Text(
                justificatif.motif,
                style: TextStyle(color: Colors.grey.shade700, fontSize: 12.5),
              ),
              if (justificatif.commentaire != null &&
                  justificatif.commentaire!.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Commentaire : ${justificatif.commentaire}',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ],
            if (canJustify) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: () => _justify(record),
                  icon: const Icon(Icons.upload_file_outlined, size: 17),
                  label: Text(
                    status == kJustificatifRefuse
                        ? 'Soumettre à nouveau'
                        : 'Justifier',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AbsencesData {
  const _AbsencesData({
    required this.semester,
    required this.situations,
    required this.records,
  });

  final Semestre? semester;
  final List<SubjectSituation> situations;
  final List<AbsenceRecord> records;
}

class _JustificationInput {
  const _JustificationInput({
    required this.motif,
    this.fileName,
    this.bytes,
  });

  final String motif;
  final String? fileName;
  final Uint8List? bytes;
}

class _JustificationDialog extends StatefulWidget {
  const _JustificationDialog({required this.record});

  final AbsenceRecord record;

  @override
  State<_JustificationDialog> createState() => _JustificationDialogState();
}

class _JustificationDialogState extends State<_JustificationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _motif = TextEditingController();
  String? _fileName;
  Uint8List? _bytes;
  bool _picking = false;

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    setState(() => _picking = true);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'png', 'jpg', 'jpeg'],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      setState(() {
        _fileName = file.name;
        _bytes = bytes;
      });
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final seance = widget.record.presence.seance;
    return AlertDialog(
      title: const Text('Soumettre un justificatif'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${seance?.matiereName ?? 'Matière'} · '
                  '${seance != null ? formatDate(seance.dateSeance) : ''}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _motif,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Motif de l’absence',
                    alignLabelWithHint: true,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().length < 5) {
                      return 'Décrivez le motif (5 caractères minimum)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _picking ? null : _pickFile,
                  icon: _picking
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.attach_file),
                  label: Text(
                    _fileName == null
                        ? 'Joindre un fichier (PDF, image)'
                        : _fileName!,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Facultatif. Stocké dans l’espace privé Supabase Storage.',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 11.5),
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
              _JustificationInput(
                motif: _motif.text.trim(),
                fileName: _fileName,
                bytes: _bytes,
              ),
            );
          },
          child: const Text('Envoyer'),
        ),
      ],
    );
  }
}
