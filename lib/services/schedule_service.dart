import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants.dart';
import '../core/utils.dart';
import '../models/academic.dart';
import 'audit_service.dart';

class ScheduleService {
  static SupabaseClient get _db => Supabase.instance.client;

  static const String seanceSelect =
      '*, affectations_enseignement!inner(*, enseignants(*, profiles(*)), '
      'classes(*), matieres(*), semestres(*))';

  static const String creneauSelect =
      '*, affectations_enseignement!inner(*, enseignants(*, profiles(*)), '
      'classes(*), matieres(*), semestres(*))';

  static List<Seance> _toSeances(dynamic rows) {
    final list = (rows as List)
        .map((row) => Seance.fromMap(row as Map<String, dynamic>))
        .toList();
    list.sort((a, b) {
      final day = a.dateSeance.compareTo(b.dateSeance);
      if (day != 0) return day;
      return timeToMinutes(a.heureDebut)
          .compareTo(timeToMinutes(b.heureDebut));
    });
    return list;
  }

  static Future<List<Seance>> seancesForTeacher(
    String enseignantId, {
    String? semestreId,
    DateTime? date,
  }) async {
    var query = _db
        .from('seances')
        .select(seanceSelect)
        .eq('affectations_enseignement.enseignant_id', enseignantId);
    if (semestreId != null) {
      query = query.eq('affectations_enseignement.semestre_id', semestreId);
    }
    if (date != null) query = query.eq('date_seance', dbDate(date));
    return _toSeances(
      await query.order('date_seance').order('heure_debut'),
    );
  }

  static Future<List<Seance>> seancesForClasse(
    String classeId, {
    String? semestreId,
    DateTime? date,
  }) async {
    var query = _db
        .from('seances')
        .select(seanceSelect)
        .eq('affectations_enseignement.classe_id', classeId);
    if (semestreId != null) {
      query = query.eq('affectations_enseignement.semestre_id', semestreId);
    }
    if (date != null) query = query.eq('date_seance', dbDate(date));
    return _toSeances(
      await query.order('date_seance').order('heure_debut'),
    );
  }

  static Future<List<Seance>> allSeances({String? semestreId}) async {
    var query = _db.from('seances').select(seanceSelect);
    if (semestreId != null) {
      query = query.eq('affectations_enseignement.semestre_id', semestreId);
    }
    return _toSeances(
      await query.order('date_seance').order('heure_debut'),
    );
  }

  static Future<Seance?> seanceById(String id) async {
    final row = await _db
        .from('seances')
        .select(seanceSelect)
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : Seance.fromMap(row);
  }

  static Future<List<Creneau>> creneauxForClasse(
    String classeId,
    String semestreId,
  ) async {
    final rows = await _db
        .from('emploi_du_temps')
        .select(creneauSelect)
        .eq('affectations_enseignement.classe_id', classeId)
        .eq('affectations_enseignement.semestre_id', semestreId)
        .order('jour_semaine')
        .order('heure_debut');
    final list = (rows as List)
        .map((row) => Creneau.fromMap(row as Map<String, dynamic>))
        .toList();
    list.sort((a, b) {
      if (a.jourSemaine != b.jourSemaine) {
        return a.jourSemaine.compareTo(b.jourSemaine);
      }
      return timeToMinutes(a.heureDebut)
          .compareTo(timeToMinutes(b.heureDebut));
    });
    return list;
  }

  /// Crée un créneau après vérification des conflits classe / enseignant,
  /// puis génère toutes les séances prédéfinies du semestre.
  static Future<int> createCreneau({
    required Affectation affectation,
    required int jourSemaine,
    required String heureDebut,
    required String heureFin,
  }) async {
    if (timeToMinutes(heureDebut) >= timeToMinutes(heureFin)) {
      throw Exception('L’heure de fin doit être après l’heure de début.');
    }

    final classeSlots = await creneauxForClasse(
      affectation.classeId,
      affectation.semestreId,
    );
    for (final slot in classeSlots.where((slot) => slot.active)) {
      if (slot.jourSemaine == jourSemaine &&
          timeRangesOverlap(
            heureDebut,
            heureFin,
            slot.heureDebut,
            slot.heureFin,
          )) {
        throw Exception(
          'Conflit : la classe a déjà un cours sur ce créneau '
          '(${slot.affectation?.matiereName ?? 'matière'} '
          '${slot.horaireLabel}).',
        );
      }
    }

    final teacherRows = await _db
        .from('emploi_du_temps')
        .select(creneauSelect)
        .eq('affectations_enseignement.enseignant_id', affectation.enseignantId)
        .eq('affectations_enseignement.semestre_id', affectation.semestreId)
        .eq('jour_semaine', jourSemaine)
        .eq('active', true);
    final teacherSlots = (teacherRows as List)
        .map((row) => Creneau.fromMap(row as Map<String, dynamic>));
    for (final slot in teacherSlots) {
      if (timeRangesOverlap(
        heureDebut,
        heureFin,
        slot.heureDebut,
        slot.heureFin,
      )) {
        throw Exception(
          'Conflit : l’enseignant a déjà un cours sur ce créneau '
          '(${slot.affectation?.classeName ?? 'classe'} '
          '${slot.horaireLabel}).',
        );
      }
    }

    final row = await _db.from('emploi_du_temps').insert({
      'affectation_id': affectation.id,
      'jour_semaine': jourSemaine,
      'heure_debut': heureDebut,
      'heure_fin': heureFin,
      'active': true,
    }).select(creneauSelect).single();

    final creneau = Creneau.fromMap(row);
    final count = await generateSessionsForCreneau(creneau);
    await AuditService.log(
      'Création d’un créneau',
      '${creneau.jourLabel} ${creneau.horaireLabel} · '
          '${affectation.classeName} · ${affectation.matiereName}',
    );
    return count;
  }

  static Future<void> setCreneauActive(String id, bool active) async {
    await _db
        .from('emploi_du_temps')
        .update({'active': active}).eq('id', id);
    await AuditService.log(
      active ? 'Activation d’un créneau' : 'Désactivation d’un créneau',
    );
  }

  static Future<void> deleteCreneau(String id) async {
    await _db.from('emploi_du_temps').delete().eq('id', id);
    await AuditService.log('Suppression d’un créneau');
  }

  /// Génère les séances du créneau pour toutes les dates du semestre.
  static Future<int> generateSessionsForCreneau(Creneau creneau) async {
    final affectation = creneau.affectation;
    if (affectation == null) return 0;
    Semestre? semestre = affectation.semestre;
    if (semestre == null) {
      final row = await _db
          .from('semestres')
          .select()
          .eq('id', affectation.semestreId)
          .maybeSingle();
      if (row != null) semestre = Semestre.fromMap(row);
    }
    if (semestre == null) return 0;

    final rows = <Map<String, dynamic>>[];
    var current = dateOnly(semestre.dateDebut);
    final end = dateOnly(semestre.dateFin);
    while (!current.isAfter(end)) {
      if (current.weekday == creneau.jourSemaine) {
        rows.add({
          'affectation_id': creneau.affectationId,
          'creneau_id': creneau.id,
          'date_seance': dbDate(current),
          'heure_debut': creneau.heureDebut,
          'heure_fin': creneau.heureFin,
          'statut': kSeancePlanifiee,
        });
      }
      current = current.add(const Duration(days: 1));
    }

    if (rows.isEmpty) return 0;
    await _db.from('seances').upsert(
          rows,
          onConflict: 'creneau_id,date_seance',
          ignoreDuplicates: true,
        );
    return rows.length;
  }

  static Future<int> regenerateForClasse(
    String classeId,
    String semestreId,
  ) async {
    final slots = await creneauxForClasse(classeId, semestreId);
    var total = 0;
    for (final slot in slots.where((slot) => slot.active)) {
      total += await generateSessionsForCreneau(slot);
    }
    await AuditService.log(
      'Régénération des séances',
      'Classe $classeId · semestre $semestreId',
    );
    return total;
  }

  /// Nombre de séances générées pour une classe sur un semestre.
  static Future<int> sessionCountForClasse(
    String classeId,
    String semestreId,
  ) async {
    final rows = await _db
        .from('seances')
        .select('id, affectations_enseignement!inner(classe_id, semestre_id)')
        .eq('affectations_enseignement.classe_id', classeId)
        .eq('affectations_enseignement.semestre_id', semestreId);
    return (rows as List).length;
  }
}
