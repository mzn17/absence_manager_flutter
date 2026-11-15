import '../models/academic.dart';

class ReportRow {
  const ReportRow({
    required this.classeId,
    required this.matiereId,
    required this.classe,
    required this.matiere,
    required this.enseignant,
    required this.etudiant,
    required this.numeroEtudiant,
    required this.totalSeances,
    required this.absences,
    required this.justifiees,
  });

  final String classeId;
  final String matiereId;
  final String classe;
  final String matiere;
  final String enseignant;
  final String etudiant;
  final String numeroEtudiant;
  final int totalSeances;
  final int absences;
  final int justifiees;

  int get nonJustifiees => (absences - justifiees).clamp(0, absences);
  double get taux => totalSeances == 0 ? 0 : absences / totalSeances;
}

class ReportBundle {
  const ReportBundle({
    required this.rows,
    required this.sessionCount,
    required this.semestre,
    this.classeFilter,
    this.matiereFilter,
    this.enseignantFilter,
  });

  final List<ReportRow> rows;
  final int sessionCount;
  final Semestre? semestre;
  final String? classeFilter;
  final String? matiereFilter;
  final String? enseignantFilter;

  int get totalAbsences =>
      rows.fold(0, (sum, row) => sum + row.absences);
  int get totalJustifiees =>
      rows.fold(0, (sum, row) => sum + row.justifiees);
  int get totalNonJustifiees =>
      rows.fold(0, (sum, row) => sum + row.nonJustifiees);
}
