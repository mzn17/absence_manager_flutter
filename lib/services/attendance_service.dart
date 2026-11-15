import 'package:supabase_flutter/supabase_flutter.dart' hide Presence;

import '../core/constants.dart';
import '../core/utils.dart';
import '../models/academic.dart';
import '../models/attendance.dart';
import '../models/people.dart';
import 'audit_service.dart';
import 'auth_service.dart';
import 'schedule_service.dart';

class AttendanceService {
  static SupabaseClient get _db => Supabase.instance.client;

  static const String _presenceSelect =
      '*, seances(*, affectations_enseignement(*, enseignants(*, profiles(*)), '
      'classes(*), matieres(*), semestres(*))), '
      'etudiants(*, profiles(*), classes(*))';

  static Future<List<Presence>> presencesForSeance(String seanceId) async {
    final rows = await _db
        .from('presences')
        .select(_presenceSelect)
        .eq('seance_id', seanceId);
    return (rows as List)
        .map((row) => Presence.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  static Future<Set<String>> delayStudentIdsForSeance(String seanceId) async {
    final rows = await _db
        .from('annonces_retard')
        .select('etudiant_id')
        .eq('seance_id', seanceId);
    return (rows as List)
        .map((row) => asStringOf(row['etudiant_id']))
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  static Future<bool> hasAnnouncedDelay({
    required String seanceId,
    required String etudiantId,
  }) async {
    final row = await _db
        .from('annonces_retard')
        .select('id')
        .eq('seance_id', seanceId)
        .eq('etudiant_id', etudiantId)
        .maybeSingle();
    return row != null;
  }

  static String asStringOf(dynamic value) => value?.toString() ?? '';

  /// Enregistre (ou corrige) l'appel, puis clôture la séance.
  static Future<void> saveAttendance({
    required Seance seance,
    required Map<String, String> statutsParEtudiant,
  }) async {
    if (statutsParEtudiant.isEmpty) {
      throw Exception('Aucun étudiant dans cette classe.');
    }

    final rows = statutsParEtudiant.entries
        .map((entry) => {
              'seance_id': seance.id,
              'etudiant_id': entry.key,
              'statut': entry.value,
              'date_enregistrement': DateTime.now().toIso8601String(),
            })
        .toList();

    await _db.from('presences').upsert(
          rows,
          onConflict: 'seance_id,etudiant_id',
        );

    await _db
        .from('seances')
        .update({'statut': kSeanceClose}).eq('id', seance.id);

    final absentCount =
        statutsParEtudiant.values.where((s) => s == kPresenceAbsent).length;
    await AuditService.log(
      'Appel enregistré',
      '${seance.classeName} · ${seance.matiereName} · '
          '${formatDate(seance.dateSeance)} · $absentCount absent(s)',
    );
  }

  /// L'étudiant annonce uniquement son retard (RG12, RG13).
  static Future<void> announceDelay({
    required String seanceId,
    required String etudiantId,
  }) async {
    final existing = await _db
        .from('annonces_retard')
        .select('id')
        .eq('seance_id', seanceId)
        .eq('etudiant_id', etudiantId)
        .maybeSingle();
    if (existing != null) {
      throw Exception('Vous avez déjà annoncé votre retard pour cette séance.');
    }

    await _db.from('annonces_retard').insert({
      'seance_id': seanceId,
      'etudiant_id': etudiantId,
      'date_annonce': DateTime.now().toIso8601String(),
    });
    await AuditService.log('Retard annoncé', 'Séance $seanceId');
  }

  static Future<List<Presence>> presencesForStudent(String etudiantId) async {
    final rows = await _db
        .from('presences')
        .select(_presenceSelect)
        .eq('etudiant_id', etudiantId)
        .order('date_enregistrement', ascending: false);
    return (rows as List)
        .map((row) => Presence.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  static Future<List<SubjectSituation>> situationsForStudent(
    Etudiant etudiant,
    Semestre semestre,
  ) async {
    if (etudiant.classeId == null) return const [];

    final sessions = await ScheduleService.seancesForClasse(
      etudiant.classeId!,
      semestreId: semestre.id,
    );
    final today = dateOnly(DateTime.now());
    final pastSessions = <Seance>[];
    for (final session in sessions) {
      if (!dateOnly(session.dateSeance).isAfter(today)) {
        pastSessions.add(session);
      }
    }

    final presences = await presencesForStudent(etudiant.id);
    final presenceBySeance = <String, Presence>{};
    for (final presence in presences) {
      presenceBySeance[presence.seanceId] = presence;
    }

    final presenceIds = presences.map((p) => p.id).toList();
    final justifiedPresenceIds = <String>{};
    if (presenceIds.isNotEmpty) {
      final justificatifs = await _db
          .from('justificatifs')
          .select('presence_id, statut')
          .eq('statut', kJustificatifAccepte)
          .inFilter('presence_id', presenceIds);
      for (final row in justificatifs as List) {
        justifiedPresenceIds.add(asStringOf(row['presence_id']));
      }
    }

    final delays = await _db
        .from('annonces_retard')
        .select('seance_id')
        .eq('etudiant_id', etudiant.id);
    final delayedSessionIds = (delays as List)
        .map((row) => asStringOf(row['seance_id']))
        .toSet();

    final stats = <String, _MutableSituation>{};
    for (final session in pastSessions) {
      final matiere = session.matiere;
      if (matiere == null) continue;
      final item = stats.putIfAbsent(
        matiere.id,
        () => _MutableSituation(matiere: matiere),
      );
      item.total++;
      final presence = presenceBySeance[session.id];
      if (presence != null && presence.isAbsent) {
        item.absences++;
        if (justifiedPresenceIds.contains(presence.id)) {
          item.justifiees++;
        }
      }
      if (delayedSessionIds.contains(session.id)) item.retards++;
    }

    final result = stats.values
        .map(
          (item) => SubjectSituation(
            matiere: item.matiere,
            totalSeances: item.total,
            absences: item.absences,
            justifiees: item.justifiees,
            retards: item.retards,
          ),
        )
        .toList();
    result.sort(
      (a, b) => a.matiere.nom.toLowerCase().compareTo(
            b.matiere.nom.toLowerCase(),
          ),
    );
    return result;
  }

  static Future<List<AbsenceRecord>> absenceRecords(
    String etudiantId, {
    String? semestreId,
  }) async {
    final presences = await presencesForStudent(etudiantId);
    final absences = presences.where((presence) {
      if (!presence.isAbsent) return false;
      if (semestreId == null) return true;
      return presence.seance?.affectation?.semestreId == semestreId;
    }).toList();

    final ids = absences.map((p) => p.id).toList();
    final byPresence = <String, Justificatif>{};
    if (ids.isNotEmpty) {
      final rows = await _db
          .from('justificatifs')
          .select(
            '*, presences(*, seances(*, affectations_enseignement(*, '
            'classes(*), matieres(*))))',
          )
          .inFilter('presence_id', ids)
          .order('date_soumission', ascending: false);
      for (final row in rows as List) {
        final justificatif =
            Justificatif.fromMap(row as Map<String, dynamic>);
        byPresence.putIfAbsent(justificatif.presenceId, () => justificatif);
      }
    }

    return absences
        .map(
          (presence) => AbsenceRecord(
            presence: presence,
            justificatif: byPresence[presence.id],
          ),
        )
        .toList();
  }

  static Future<Map<String, int>> delaysForStudent(
    String etudiantId,
  ) async {
    final rows = await _db
        .from('annonces_retard')
        .select('seance_id')
        .eq('etudiant_id', etudiantId);
    final result = <String, int>{};
    for (final row in rows as List) {
      final id = asStringOf(row['seance_id']);
      result[id] = (result[id] ?? 0) + 1;
    }
    return result;
  }

  static Future<String?> currentStudentId() async {
    final user = AuthService.currentUser;
    if (user == null) return null;
    final row = await _db
        .from('etudiants')
        .select('id')
        .eq('profile_id', user.id)
        .maybeSingle();
    return row == null ? null : asStringOf(row['id']);
  }
}

class _MutableSituation {
  _MutableSituation({required this.matiere});

  final Matiere matiere;
  int total = 0;
  int absences = 0;
  int justifiees = 0;
  int retards = 0;
}
