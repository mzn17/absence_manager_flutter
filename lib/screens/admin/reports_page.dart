import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/academic.dart';
import '../../models/people.dart';
import '../../models/report.dart';
import '../../services/report_service.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  _ReportOptions? _options;
  bool _loadingOptions = true;
  Object? _optionsError;
  Semestre? _semester;
  String? _classeId;
  String? _matiereId;
  String? _enseignantId;
  Future<ReportBundle>? _future;
  bool _exporting = false;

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
        SchoolService.matieres(),
        SchoolService.enseignants(),
      ]);
      final semesters = results[0] as List<Semestre>;
      final active = semesters.where((s) => s.isActive).toList();
      if (!mounted) return;
      setState(() {
        _options = _ReportOptions(
          semesters: semesters,
          classes: results[1] as List<Classe>,
          subjects: results[2] as List<Matiere>,
          teachers: results[3] as List<Enseignant>,
        );
        _semester = active.isNotEmpty
            ? active.first
            : (semesters.isEmpty ? null : semesters.first);
        _loadingOptions = false;
        _reload();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingOptions = false;
        _optionsError = error;
      });
    }
  }

  void _reload() {
    final semester = _semester;
    if (semester == null) {
      setState(() => _future = null);
      return;
    }
    setState(() {
      _future = ReportService.build(
        semestre: semester,
        classeId: _classeId,
        matiereId: _matiereId,
        enseignantId: _enseignantId,
      );
    });
  }

  Future<void> _exportCsv(ReportBundle bundle) async {
    setState(() => _exporting = true);
    try {
      final bytes = Uint8List.fromList(
        utf8.encode(ReportService.toCsv(bundle)),
      );
      await FileSaver.instance.saveFile(
        name: 'rapport_absences_${DateTime.now().millisecondsSinceEpoch}',
        bytes: bytes,
        fileExtension: 'csv',
        mimeType: MimeType.csv,
      );
      if (mounted) showSuccess(context, 'Export CSV enregistré.');
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportPdf(ReportBundle bundle) async {
    setState(() => _exporting = true);
    try {
      final document = pw.Document();
      document.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(26),
          build: (context) => [
            pw.Text(
              'Rapport d’absences — AbsenceManager',
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              '${bundle.semestre?.libelle ?? ''} · '
              '${bundle.semestre?.anneeUniversitaire ?? ''} · '
              '${bundle.sessionCount} séance(s) · '
              '${bundle.totalAbsences} absence(s) · '
              '${bundle.totalJustifiees} justifiée(s)',
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.SizedBox(height: 14),
            pw.TableHelper.fromTextArray(
              headers: const [
                'Classe',
                'Matière',
                'Étudiant',
                'Séances',
                'Abs.',
                'Just.',
                'Taux',
              ],
              data: bundle.rows
                  .map(
                    (row) => [
                      row.classe,
                      row.matiere,
                      row.etudiant,
                      '${row.totalSeances}',
                      '${row.absences}',
                      '${row.justifiees}',
                      '${(row.taux * 100).toStringAsFixed(1)} %',
                    ],
                  )
                  .toList(),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.blueGrey100),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 8,
              ),
              cellStyle: const pw.TextStyle(fontSize: 7.5),
              cellAlignment: pw.Alignment.centerLeft,
            ),
          ],
        ),
      );
      final bytes = await document.save();
      await FileSaver.instance.saveFile(
        name: 'rapport_absences_${DateTime.now().millisecondsSinceEpoch}',
        bytes: bytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
      if (mounted) showSuccess(context, 'Export PDF enregistré.');
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      onRefresh: () async => _loadOptions(),
      children: [
        PageHeader(
          title: 'Rapports et statistiques',
          subtitle: 'Analysez les absences par classe, matière et enseignant.',
          icon: Icons.bar_chart_outlined,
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
        else if (_options == null || _options!.semesters.isEmpty)
          const EmptyState(
            icon: Icons.event_note_outlined,
            message: 'Créez d’abord un semestre pour générer des rapports.',
          )
        else
          _buildBody(_options!),
      ],
    );
  }

  Widget _buildBody(_ReportOptions options) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 230,
                child: _dropdown<String?>(
                  label: 'Semestre',
                  icon: Icons.event_note_outlined,
                  value: _semester?.id,
                  items: options.semesters
                      .map(
                        (item) => DropdownMenuItem(
                          value: item.id,
                          child: Text(item.libelle),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    final selected = options.semesters
                        .where((s) => s.id == value)
                        .toList();
                    if (selected.isEmpty) return;
                    _semester = selected.first;
                    _reload();
                  },
                ),
              ),
              SizedBox(
                width: 190,
                child: _dropdown<String?>(
                  label: 'Classe',
                  icon: Icons.groups_outlined,
                  value: _classeId,
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Toutes'),
                    ),
                    ...options.classes.map(
                      (item) => DropdownMenuItem<String?>(
                        value: item.id,
                        child: Text(item.nom),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    _classeId = value;
                    _reload();
                  },
                ),
              ),
              SizedBox(
                width: 190,
                child: _dropdown<String?>(
                  label: 'Matière',
                  icon: Icons.menu_book_outlined,
                  value: _matiereId,
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Toutes'),
                    ),
                    ...options.subjects.map(
                      (item) => DropdownMenuItem<String?>(
                        value: item.id,
                        child: Text(item.nom),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    _matiereId = value;
                    _reload();
                  },
                ),
              ),
              SizedBox(
                width: 210,
                child: _dropdown<String?>(
                  label: 'Enseignant',
                  icon: Icons.co_present_outlined,
                  value: _enseignantId,
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Tous'),
                    ),
                    ...options.teachers.map(
                      (item) => DropdownMenuItem<String?>(
                        value: item.id,
                        child: Text(item.name),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    _enseignantId = value;
                    _reload();
                  },
                ),
              ),
              FilledButton.icon(
                onPressed: _reload,
                icon: const Icon(Icons.filter_alt_outlined),
                label: const Text('Appliquer'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_future == null)
          const EmptyState(message: 'Sélectionnez un semestre.')
        else
          AsyncView<ReportBundle>(
            future: _future!,
            onRetry: _reload,
            builder: (bundle) => _buildReport(bundle),
          ),
      ],
    );
  }

  Widget _dropdown<T>({
    required String label,
    required IconData icon,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          isExpanded: true,
          value: value,
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildReport(ReportBundle bundle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 850 ? 4 : 2;
            final width =
                (constraints.maxWidth - (columns - 1) * 12) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: width,
                  child: StatCard(
                    label: 'Séances',
                    value: '${bundle.sessionCount}',
                    icon: Icons.event_available_outlined,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: StatCard(
                    label: 'Absences',
                    value: '${bundle.totalAbsences}',
                    icon: Icons.person_off_outlined,
                    color: const Color(0xFFB91C1C),
                  ),
                ),
                SizedBox(
                  width: width,
                  child: StatCard(
                    label: 'Justifiées',
                    value: '${bundle.totalJustifiees}',
                    icon: Icons.verified_outlined,
                    color: const Color(0xFF15803D),
                  ),
                ),
                SizedBox(
                  width: width,
                  child: StatCard(
                    label: 'Non justifiées',
                    value: '${bundle.totalNonJustifiees}',
                    icon: Icons.report_gmailerrorred_outlined,
                    color: const Color(0xFFB45309),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${bundle.rows.length} ligne(s) · filtres appliqués',
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _exporting || bundle.rows.isEmpty
                    ? null
                    : () => _exportCsv(bundle),
                icon: const Icon(Icons.table_view_outlined, size: 18),
                label: const Text('Excel / CSV'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _exporting || bundle.rows.isEmpty
                    ? null
                    : () => _exportPdf(bundle),
                icon: _exporting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('PDF'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (bundle.rows.isEmpty)
          const EmptyState(
            icon: Icons.bar_chart_outlined,
            message: 'Aucune donnée pour ces filtres.',
          )
        else
          AppCard(
            padding: const EdgeInsets.all(8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStatePropertyAll(
                  softColor(AppTheme.primary),
                ),
                columnSpacing: 22,
                columns: const [
                  DataColumn(label: Text('Classe')),
                  DataColumn(label: Text('Matière')),
                  DataColumn(label: Text('Étudiant')),
                  DataColumn(label: Text('Séances'), numeric: true),
                  DataColumn(label: Text('Abs.'), numeric: true),
                  DataColumn(label: Text('Just.'), numeric: true),
                  DataColumn(label: Text('Taux'), numeric: true),
                ],
                rows: bundle.rows
                    .map(
                      (row) => DataRow(
                        cells: [
                          DataCell(Text(row.classe)),
                          DataCell(Text(row.matiere)),
                          DataCell(
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(row.etudiant),
                                Text(
                                  row.numeroEtudiant,
                                  style: TextStyle(
                                    color: Colors.grey.shade500,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          DataCell(Text('${row.totalSeances}')),
                          DataCell(Text('${row.absences}')),
                          DataCell(Text('${row.justifiees}')),
                          DataCell(
                            Text(
                              '${(row.taux * 100).toStringAsFixed(1)} %',
                              style: TextStyle(
                                color: row.taux >= 0.2
                                    ? Colors.red.shade700
                                    : Colors.grey.shade800,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
      ],
    );
  }
}

class _ReportOptions {
  const _ReportOptions({
    required this.semesters,
    required this.classes,
    required this.subjects,
    required this.teachers,
  });

  final List<Semestre> semesters;
  final List<Classe> classes;
  final List<Matiere> subjects;
  final List<Enseignant> teachers;
}
