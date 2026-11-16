import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants.dart';
import '../core/utils.dart';
import '../models/academic.dart';
import '../models/people.dart';
import 'audit_service.dart';
import 'auth_service.dart';

class DashboardData {
  const DashboardData({
    required this.etudiants,
    required this.enseignants,
    required this.classes,
    required this.matieres,
    required this.seancesAujourdhui,
    required this.semestreActif,
  });

  final int etudiants;
  final int enseignants;
  final int classes;
  final int matieres;
  final int seancesAujourdhui;
  final Semestre? semestreActif;
}

class SchoolService {
  static SupabaseClient get _db => Supabase.instance.client;

  static Future<int> _count(String table) async {
    final rows = await _db.from(table).select('id');
    return (rows as List).length;
  }

  static Future<DashboardData> dashboard() async {
    final today = dbDate(DateTime.now());
    final results = await Future.wait<dynamic>([
      _count('etudiants'),
      _count('enseignants'),
      _count('classes'),
      _count('matieres'),
      _db.from('seances').select('id').eq('date_seance', today),
      activeSemester(),
    ]);

    return DashboardData(
      etudiants: results[0] as int,
      enseignants: results[1] as int,
      classes: results[2] as int,
      matieres: results[3] as int,
      seancesAujourdhui: (results[4] as List).length,
      semestreActif: results[5] as Semestre?,
    );
  }

  // ---------------------------------------------------------------------------
  // Semestres
  // ---------------------------------------------------------------------------

  static Future<List<Semestre>> semesters() async {
    final rows = await _db
        .from('semestres')
        .select()
        .order('date_debut', ascending: false);
    return (rows as List)
        .map((row) => Semestre.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  static Future<Semestre?> activeSemester() async {
    final row = await _db
        .from('semestres')
        .select()
        .eq('statut', kSemestreActif)
        .order('date_debut', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : Semestre.fromMap(row);
  }

  static Future<void> saveSemester({
    String? id,
    required String libelle,
    required String anneeUniversitaire,
    required DateTime dateDebut,
    required DateTime dateFin,
  }) async {
    final payload = {
      'libelle': libelle.trim(),
      'annee_universitaire': anneeUniversitaire.trim(),
      'date_debut': dbDate(dateDebut),
      'date_fin': dbDate(dateFin),
    };
    if (id == null) {
      await _db.from('semestres').insert({...payload, 'statut': kSemestrePrepare});
      await AuditService.log('Création d’un semestre', libelle);
    } else {
      await _db.from('semestres').update(payload).eq('id', id);
      await AuditService.log('Modification d’un semestre', libelle);
    }
  }

  static Future<void> setSemesterStatus(String id, String statut) async {
    if (statut == kSemestreActif) {
      await _db
          .from('semestres')
          .update({'statut': kSemestrePrepare})
          .eq('statut', kSemestreActif);
    }
    await _db.from('semestres').update({'statut': statut}).eq('id', id);
    await AuditService.log('Changement de statut d’un semestre', statut);
  }

  static Future<void> deleteSemester(String id) async {
    await _db.from('semestres').delete().eq('id', id);
    await AuditService.log('Suppression d’un semestre');
  }

  // ---------------------------------------------------------------------------
  // Classes
  // ---------------------------------------------------------------------------

  static Future<List<Classe>> classes() async {
    final rows = await _db.from('classes').select().order('nom');
    return (rows as List)
        .map((row) => Classe.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  static Future<void> saveClasse({
    String? id,
    required String nom,
    required String niveau,
  }) async {
    final payload = {'nom': nom.trim(), 'niveau': niveau.trim()};
    if (id == null) {
      await _db.from('classes').insert(payload);
      await AuditService.log('Création d’une classe', nom);
    } else {
      await _db.from('classes').update(payload).eq('id', id);
      await AuditService.log('Modification d’une classe', nom);
    }
  }

  static Future<void> deleteClasse(String id) async {
    await _db.from('classes').delete().eq('id', id);
    await AuditService.log('Suppression d’une classe');
  }

  // ---------------------------------------------------------------------------
  // Matières
  // ---------------------------------------------------------------------------

  static Future<List<Matiere>> matieres() async {
    final rows = await _db.from('matieres').select().order('nom');
    return (rows as List)
        .map((row) => Matiere.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  static Future<void> saveMatiere({
    String? id,
    required String nom,
    required int seuilAbsences,
  }) async {
    final payload = {'nom': nom.trim(), 'seuil_absences': seuilAbsences};
    if (id == null) {
      await _db.from('matieres').insert(payload);
      await AuditService.log('Création d’une matière', nom);
    } else {
      await _db.from('matieres').update(payload).eq('id', id);
      await AuditService.log('Modification d’une matière', nom);
    }
  }

  static Future<void> deleteMatiere(String id) async {
    await _db.from('matieres').delete().eq('id', id);
    await AuditService.log('Suppression d’une matière');
  }

  // ---------------------------------------------------------------------------
  // Enseignants
  // ---------------------------------------------------------------------------

  static Future<List<Enseignant>> enseignants() async {
    final rows = await _db
        .from('enseignants')
        .select('*, profiles(*)');
    final list = (rows as List)
        .map((row) => Enseignant.fromMap(row as Map<String, dynamic>))
        .toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  static Future<Enseignant?> enseignantForProfile(String profileId) async {
    final row = await _db
        .from('enseignants')
        .select('*, profiles(*)')
        .eq('profile_id', profileId)
        .maybeSingle();
    return row == null ? null : Enseignant.fromMap(row);
  }

  static Future<Enseignant> createEnseignant({
    required String nom,
    required String prenom,
    required String email,
    required String password,
  }) async {
    final profile = await AuthService.createAccount(
      email: email,
      password: password,
      nom: nom,
      prenom: prenom,
      role: kRoleEnseignant,
    );

    late final Enseignant enseignant;
    try {
      final row = await _db
          .from('enseignants')
          .insert({'profile_id': profile.id})
          .select('*, profiles(*)')
          .single();
      enseignant = Enseignant.fromMap(row);
    } catch (error) {
      throw Exception(
        'Le compte ${profile.fullNameOf} a été créé avec le rôle '
        '« enseignant », mais sa fiche enseignant n’a pas pu être '
        'enregistrée : ${errorMessage(error)}',
      );
    }

    await AuditService.log('Création d’un enseignant', profile.fullNameOf);
    return enseignant;
  }

  static Future<void> updateEnseignant({
    required Enseignant enseignant,
    required String nom,
    required String prenom,
  }) async {
    await AuthService.updateProfile(
      id: enseignant.profileId,
      nom: nom,
      prenom: prenom,
    );
    await AuditService.log('Modification d’un enseignant', '$prenom $nom');
  }

  static Future<void> deleteEnseignant(Enseignant enseignant) async {
    await _db.from('enseignants').delete().eq('id', enseignant.id);
    await AuditService.log('Suppression d’un enseignant', enseignant.name);
  }

  // ---------------------------------------------------------------------------
  // Étudiants
  // ---------------------------------------------------------------------------

  static Future<List<Etudiant>> etudiants() async {
    final rows = await _db
        .from('etudiants')
        .select('*, profiles(*), classes(*)');
    final list = (rows as List)
        .map((row) => Etudiant.fromMap(row as Map<String, dynamic>))
        .toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  static Future<List<Etudiant>> etudiantsForClasse(String classeId) async {
    final rows = await _db
        .from('etudiants')
        .select('*, profiles(*), classes(*)')
        .eq('classe_id', classeId);
    final list = (rows as List)
        .map((row) => Etudiant.fromMap(row as Map<String, dynamic>))
        .toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  static Future<Etudiant?> etudiantForProfile(String profileId) async {
    final row = await _db
        .from('etudiants')
        .select('*, profiles(*), classes(*)')
        .eq('profile_id', profileId)
        .maybeSingle();
    return row == null ? null : Etudiant.fromMap(row);
  }

  static Future<Etudiant> createEtudiant({
    required String nom,
    required String prenom,
    required String email,
    required String password,
    required String numeroEtudiant,
    required String classeId,
  }) async {
    final profile = await AuthService.createAccount(
      email: email,
      password: password,
      nom: nom,
      prenom: prenom,
      role: kRoleEtudiant,
    );

    late final Etudiant etudiant;
    try {
      final row = await _db.from('etudiants').insert({
        'profile_id': profile.id,
        'numero_etudiant': numeroEtudiant.trim(),
        'classe_id': classeId,
      }).select('*, profiles(*), classes(*)').single();
      etudiant = Etudiant.fromMap(row);
    } catch (error) {
      throw Exception(
        'Le compte ${profile.fullNameOf} a été créé avec le rôle '
        '« étudiant », mais son inscription n’a pas pu être enregistrée : '
        '${errorMessage(error)}',
      );
    }

    await AuditService.log('Inscription d’un étudiant', profile.fullNameOf);
    return etudiant;
  }

  static Future<void> updateEtudiant({
    required Etudiant etudiant,
    required String nom,
    required String prenom,
    required String numeroEtudiant,
    required String classeId,
  }) async {
    await AuthService.updateProfile(
      id: etudiant.profileId,
      nom: nom,
      prenom: prenom,
    );
    await _db.from('etudiants').update({
      'numero_etudiant': numeroEtudiant.trim(),
      'classe_id': classeId,
    }).eq('id', etudiant.id);
    await AuditService.log('Modification d’un étudiant', etudiant.name);
  }

  static Future<void> deleteEtudiant(Etudiant etudiant) async {
    await _db.from('etudiants').delete().eq('id', etudiant.id);
    await AuditService.log('Suppression d’un étudiant', etudiant.name);
  }

  // ---------------------------------------------------------------------------
  // Affectations
  // ---------------------------------------------------------------------------

  static Future<List<Affectation>> affectations({
    String? semestreId,
    String? enseignantId,
    String? classeId,
  }) async {
    var query = _db.from('affectations_enseignement').select(
          '*, enseignants(*, profiles(*)), classes(*), matieres(*), semestres(*)',
        );
    if (semestreId != null) query = query.eq('semestre_id', semestreId);
    if (enseignantId != null) query = query.eq('enseignant_id', enseignantId);
    if (classeId != null) query = query.eq('classe_id', classeId);
    final rows = await query;
    return (rows as List)
        .map((row) => Affectation.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  static Future<void> createAffectation({
    required String semestreId,
    required String enseignantId,
    required String classeId,
    required String matiereId,
  }) async {
    await _db.from('affectations_enseignement').insert({
      'semestre_id': semestreId,
      'enseignant_id': enseignantId,
      'classe_id': classeId,
      'matiere_id': matiereId,
      'active': true,
    });
    await AuditService.log('Création d’une affectation');
  }

  static Future<void> toggleAffectation(String id, bool active) async {
    await _db
        .from('affectations_enseignement')
        .update({'active': active}).eq('id', id);
    await AuditService.log(
      active ? 'Activation d’une affectation' : 'Désactivation d’une affectation',
    );
  }

  static Future<void> deleteAffectation(String id) async {
    await _db.from('affectations_enseignement').delete().eq('id', id);
    await AuditService.log('Suppression d’une affectation');
  }
}
