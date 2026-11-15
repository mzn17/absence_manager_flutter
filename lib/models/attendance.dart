import '../core/constants.dart';
import 'academic.dart';
import 'parsing.dart';
import 'people.dart';

class Presence {
  const Presence({
    required this.id,
    required this.seanceId,
    required this.etudiantId,
    required this.statut,
    this.dateEnregistrement,
    this.etudiant,
    this.seance,
  });

  final String id;
  final String seanceId;
  final String etudiantId;
  final String statut;
  final DateTime? dateEnregistrement;
  final Etudiant? etudiant;
  final Seance? seance;

  bool get isAbsent => statut == kPresenceAbsent;

  factory Presence.fromMap(Map<String, dynamic> map) {
    final etudiantMap = asMap(map['etudiants']);
    final seanceMap = asMap(map['seances']);
    return Presence(
      id: asString(map['id']),
      seanceId: asString(map['seance_id']),
      etudiantId: asString(map['etudiant_id']),
      statut: asString(map['statut'], kPresencePresent),
      dateEnregistrement: asDateTime(map['date_enregistrement']),
      etudiant: etudiantMap == null ? null : Etudiant.fromMap(etudiantMap),
      seance: seanceMap == null ? null : Seance.fromMap(seanceMap),
    );
  }
}

class AnnonceRetard {
  const AnnonceRetard({
    required this.id,
    required this.seanceId,
    required this.etudiantId,
    this.dateAnnonce,
  });

  final String id;
  final String seanceId;
  final String etudiantId;
  final DateTime? dateAnnonce;

  factory AnnonceRetard.fromMap(Map<String, dynamic> map) {
    return AnnonceRetard(
      id: asString(map['id']),
      seanceId: asString(map['seance_id']),
      etudiantId: asString(map['etudiant_id']),
      dateAnnonce: asDateTime(map['date_annonce']),
    );
  }
}

class Justificatif {
  const Justificatif({
    required this.id,
    required this.presenceId,
    required this.motif,
    required this.statut,
    this.fichierUrl,
    this.commentaire,
    this.traitePar,
    this.dateSoumission,
    this.presence,
  });

  final String id;
  final String presenceId;
  final String motif;
  final String statut;
  final String? fichierUrl;
  final String? commentaire;
  final String? traitePar;
  final DateTime? dateSoumission;
  final Presence? presence;

  Etudiant? get etudiant => presence?.etudiant;
  Seance? get seance => presence?.seance;

  factory Justificatif.fromMap(Map<String, dynamic> map) {
    final presenceMap = asMap(map['presences']);
    return Justificatif(
      id: asString(map['id']),
      presenceId: asString(map['presence_id']),
      motif: asString(map['motif']),
      statut: asString(map['statut'], kJustificatifEnAttente),
      fichierUrl: map['fichier_url']?.toString(),
      commentaire: map['commentaire']?.toString(),
      traitePar: map['traite_par']?.toString(),
      dateSoumission: asDateTime(map['date_soumission']),
      presence:
          presenceMap == null ? null : Presence.fromMap(presenceMap),
    );
  }
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.utilisateurId,
    required this.titre,
    required this.message,
    required this.lu,
    this.dateCreation,
  });

  final String id;
  final String utilisateurId;
  final String titre;
  final String message;
  final bool lu;
  final DateTime? dateCreation;

  factory AppNotification.fromMap(Map<String, dynamic> map) {
    return AppNotification(
      id: asString(map['id']),
      utilisateurId: asString(map['utilisateur_id']),
      titre: asString(map['titre']),
      message: asString(map['message']),
      lu: asBool(map['lu']),
      dateCreation: asDateTime(map['date_creation']),
    );
  }
}

class AbsenceRecord {
  const AbsenceRecord({required this.presence, this.justificatif});

  final Presence presence;
  final Justificatif? justificatif;

  Justificatif? get currentJustificatif => justificatif;
  bool get isJustified =>
      justificatif?.statut == kJustificatifAccepte;
}

class SubjectSituation {  const SubjectSituation({
    required this.matiere,
    required this.totalSeances,
    required this.absences,
    required this.justifiees,
    required this.retards,
  });

  final Matiere matiere;
  final int totalSeances;
  final int absences;
  final int justifiees;
  final int retards;

  int get nonJustifiees => (absences - justifiees).clamp(0, absences);
  double get tauxAbsence =>
      totalSeances == 0 ? 0 : absences / totalSeances;
  bool get seuilAtteint => absences >= matiere.seuilAbsences;
  bool get procheSeuil =>
      !seuilAtteint && absences >= (matiere.seuilAbsences - 1).clamp(1, 99);
}
