import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants.dart';
import '../core/utils.dart';
import '../models/academic.dart';
import '../models/people.dart';
import '../models/report.dart';
import 'schedule_service.dart';

class ReportService {
  static SupabaseClient get _db => Supabase.instance.client;

  static List<List<T>> _chunks<T>(List<T> values, [int size = 200]) {
    final result = <List<T>>[];
    for (var index = 0; index < values.length; index += size) {
      final end = (index + size < values.length) ? index + size : values.length;
      result.add(values.sublist(index, end));
    }
    return result;
  }

  static Future<ReportBundle> build({
    required Semestre semestre,
    String? classeId,
    String? matiereId,
    String? enseignantId,
  }) async {
    var query = _db
        .from('seances')
        .select(ScheduleService.seanceSelect)
        .eq('affectations_enseignement.semestre_id', semestre.id)
        .lte('date_seance', dbDate(DateTime.now()));
    if (classeId != null) {
      query = query.eq('affectations_enseignement.classe_id', classeId);
    }
    if (matiereId != null) {
      query = query.eq('affectations_enseignement.matiere_id', matiereId);
    }
    if (enseignantId != null) {
      query = query.eq('affectations_enseignement.enseignant_id', enseignantId);
    }

    final sessionRows = await query;
    final sessions = (sessionRows as List)
        .map((row) => Seance.fromMap(row as Map<String, dynamic>))
        .toList();

    if (sessions.isEmpty) {
      return ReportBundle(
        rows: const [],
        sessionCount: 0,
        semestre: semestre,
        classeFilter: classeId,
        matiereFilter: matiereId,
        enseignantFilter: enseignantId,
      );
    }

    final sessionsByKey = <String, int>{};
    final metadata = <String, Seance>{};
    final classeIds = <String>{};
    for (final session in sessions) {
      final aff = session.affectation;
      if (aff == null) continue;
      final key = '${aff.classeId}|${aff.matiereId}';
      sessionsByKey[key] = (sessionsByKey[key] ?? 0) + 1;
      metadata.putIfAbsent(key, () => session);
      classeIds.add(aff.classeId);
    }

    final sessionIds = sessions.map((s) => s.id).toList();
    final presenceRows = <Map<String, dynamic>>[];
    for (final chunk in _chunks(sessionIds)) {
      final rows = await _db
          .from('presences')
          .select('id, etudiant_id, seance_id, statut')
          .inFilter('seance_id', chunk);
      presenceRows.addAll(
        (rows as List).cast<Map<String, dynamic>>(),
      );
    }

    final absenceCounts = <String, int>{};
    final absentPresenceIds = <String>[];
    final seanceById = {for (final s in sessions) s.id: s};
    for (final row in presenceRows) {
      if (row['statut'] != kPresenceAbsent) continue;
      final seance = seanceById[row['seance_id']?.toString()];
      final aff = seance?.affectation;
      if (aff == null) continue;
      final key = '${row['etudiant_id']}|${aff.matiereId}';
      absenceCounts[key] = (absenceCounts[key] ?? 0) + 1;
      final presenceId = row['id']?.toString();
      if (presenceId != null) absentPresenceIds.add(presenceId);
    }

    final justifiedCounts = <String, int>{};
    if (absentPresenceIds.isNotEmpty) {
      final presenceStudent = {
        for (final row in presenceRows)
          row['id']?.toString(): row['etudiant_id']?.toString(),
      };
      for (final chunk in _chunks(absentPresenceIds)) {
        final rows = await _db
            .from('justificatifs')
            .select('presence_id')
            .eq('statut', kJustificatifAccepte)
            .inFilter('presence_id', chunk);
        for (final row in rows as List) {
          final presenceId = row['presence_id']?.toString();
          final studentId = presenceStudent[presenceId];
          final presence = presenceRows.firstWhere(
            (p) => p['id']?.toString() == presenceId,
            orElse: () => const {},
          );
          final seance = seanceById[presence['seance_id']?.toString()];
          final aff = seance?.affectation;
          if (studentId == null || aff == null) continue;
          final key = '$studentId|${aff.matiereId}';
          justifiedCounts[key] = (justifiedCounts[key] ?? 0) + 1;
        }
      }
    }

    final studentRows = <Etudiant>[];
    for (final chunk in _chunks(classeIds.toList())) {
      final rows = await _db
          .from('etudiants')
          .select('*, profiles(*), classes(*)')
          .inFilter('classe_id', chunk);
      studentRows.addAll(
        (rows as List)
            .map((row) => Etudiant.fromMap(row as Map<String, dynamic>)),
      );
    }

    final reportRows = <ReportRow>[];
    for (final student in studentRows) {
      if (student.classeId == null) continue;
      for (final entry in sessionsByKey.entries) {
        final parts = entry.key.split('|');
        if (parts.length < 2 || parts[0] != student.classeId) continue;
        final session = metadata[entry.key];
        final aff = session?.affectation;
        if (aff == null) continue;
        final key = '${student.id}|${aff.matiereId}';
        final absences = absenceCounts[key] ?? 0;
        final justified = (justifiedCounts[key] ?? 0).clamp(0, absences);
        reportRows.add(
          ReportRow(
            classeId: aff.classeId,
            matiereId: aff.matiereId,
            classe: aff.classeName,
            matiere: aff.matiereName,
            enseignant: aff.enseignantName,
            etudiant: student.name,
            numeroEtudiant: student.numeroEtudiant,
            totalSeances: entry.value,
            absences: absences,
            justifiees: justified,
          ),
        );
      }
    }

    reportRows.sort((a, b) {
      final classe = a.classe.toLowerCase().compareTo(b.classe.toLowerCase());
      if (classe != 0) return classe;
      final etudiant =
          a.etudiant.toLowerCase().compareTo(b.etudiant.toLowerCase());
      if (etudiant != 0) return etudiant;
      return a.matiere.toLowerCase().compareTo(b.matiere.toLowerCase());
    });

    return ReportBundle(
      rows: reportRows,
      sessionCount: sessions.length,
      semestre: semestre,
      classeFilter: classeId,
      matiereFilter: matiereId,
      enseignantFilter: enseignantId,
    );
  }

  static String toCsv(ReportBundle bundle) {
    final buffer = StringBuffer(
      'Classe;Matière;Enseignant;Étudiant;N° étudiant;'
      'Séances;Absences;Justifiées;Non justifiées;Taux\n',
    );
    for (final row in bundle.rows) {
      buffer
        ..write(_csv(row.classe))
        ..write(';')
        ..write(_csv(row.matiere))
        ..write(';')
        ..write(_csv(row.enseignant))
        ..write(';')
        ..write(_csv(row.etudiant))
        ..write(';')
        ..write(_csv(row.numeroEtudiant))
        ..write(';')
        ..write(row.totalSeances)
        ..write(';')
        ..write(row.absences)
        ..write(';')
        ..write(row.justifiees)
        ..write(';')
        ..write(row.nonJustifiees)
        ..write(';')
        ..write('${(row.taux * 100).toStringAsFixed(1).replaceAll('.', ',')} %')
        ..write('\n');
    }
    return '\uFEFF$buffer';
  }

  static String _csv(String value) {
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }
}
