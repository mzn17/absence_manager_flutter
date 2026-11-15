import '../core/constants.dart';
import '../core/utils.dart';
import 'parsing.dart';
import 'people.dart';

class Matiere {
  const Matiere({
    required this.id,
    required this.nom,
    required this.seuilAbsences,
  });

  final String id;
  final String nom;
  final int seuilAbsences;

  factory Matiere.fromMap(Map<String, dynamic> map) {
    return Matiere(
      id: asString(map['id']),
      nom: asString(map['nom']),
      seuilAbsences: asInt(map['seuil_absences'], 3),
    );
  }
}

class Semestre {
  const Semestre({
    required this.id,
    required this.libelle,
    required this.anneeUniversitaire,
    required this.dateDebut,
    required this.dateFin,
    required this.statut,
  });

  final String id;
  final String libelle;
  final String anneeUniversitaire;
  final DateTime dateDebut;
  final DateTime dateFin;
  final String statut;

  bool get isActive => statut == kSemestreActif;
  String get periodLabel =>
      '${formatDate(dateDebut)} → ${formatDate(dateFin)}';

  factory Semestre.fromMap(Map<String, dynamic> map) {
    final now = DateTime.now();
    return Semestre(
      id: asString(map['id']),
      libelle: asString(map['libelle']),
      anneeUniversitaire: asString(map['annee_universitaire']),
      dateDebut: asDate(map['date_debut']) ?? now,
      dateFin: asDate(map['date_fin']) ?? now,
      statut: asString(map['statut'], kSemestrePrepare),
    );
  }
}

class Affectation {
  const Affectation({
    required this.id,
    required this.semestreId,
    required this.enseignantId,
    required this.classeId,
    required this.matiereId,
    required this.active,
    this.enseignant,
    this.classe,
    this.matiere,
    this.semestre,
  });

  final String id;
  final String semestreId;
  final String enseignantId;
  final String classeId;
  final String matiereId;
  final bool active;
  final Enseignant? enseignant;
  final Classe? classe;
  final Matiere? matiere;
  final Semestre? semestre;

  String get classeName => classe?.nom ?? 'Classe';
  String get matiereName => matiere?.nom ?? 'Matière';
  String get enseignantName => enseignant?.name ?? 'Enseignant';

  factory Affectation.fromMap(Map<String, dynamic> map) {
    final enseignantMap = asMap(map['enseignants']);
    final classeMap = asMap(map['classes']);
    final matiereMap = asMap(map['matieres']);
    final semestreMap = asMap(map['semestres']);
    return Affectation(
      id: asString(map['id']),
      semestreId: asString(map['semestre_id']),
      enseignantId: asString(map['enseignant_id']),
      classeId: asString(map['classe_id']),
      matiereId: asString(map['matiere_id']),
      active: asBool(map['active'], true),
      enseignant: enseignantMap == null ? null : Enseignant.fromMap(enseignantMap),
      classe: classeMap == null ? null : Classe.fromMap(classeMap),
      matiere: matiereMap == null ? null : Matiere.fromMap(matiereMap),
      semestre: semestreMap == null ? null : Semestre.fromMap(semestreMap),
    );
  }
}

class Creneau {
  const Creneau({
    required this.id,
    required this.affectationId,
    required this.jourSemaine,
    required this.heureDebut,
    required this.heureFin,
    required this.active,
    this.affectation,
  });

  final String id;
  final String affectationId;
  final int jourSemaine;
  final String heureDebut;
  final String heureFin;
  final bool active;
  final Affectation? affectation;

  String get jourLabel => weekdayLabel(jourSemaine);
  String get horaireLabel => formatTimeRange(heureDebut, heureFin);

  factory Creneau.fromMap(Map<String, dynamic> map) {
    final affectationMap = asMap(map['affectations_enseignement']);
    return Creneau(
      id: asString(map['id']),
      affectationId: asString(map['affectation_id']),
      jourSemaine: asInt(map['jour_semaine'], 1),
      heureDebut: asString(map['heure_debut'], '08:00:00'),
      heureFin: asString(map['heure_fin'], '10:00:00'),
      active: asBool(map['active'], true),
      affectation:
          affectationMap == null ? null : Affectation.fromMap(affectationMap),
    );
  }
}

class Seance {
  const Seance({
    required this.id,
    required this.affectationId,
    required this.creneauId,
    required this.dateSeance,
    required this.heureDebut,
    required this.heureFin,
    required this.statut,
    this.affectation,
  });

  final String id;
  final String affectationId;
  final String creneauId;
  final DateTime dateSeance;
  final String heureDebut;
  final String heureFin;
  final String statut;
  final Affectation? affectation;

  bool get isClosed => statut == kSeanceClose;
  bool get isToday {
    final today = dateOnly(DateTime.now());
    return dateOnly(dateSeance) == today;
  }

  bool get isPast => dateOnly(dateSeance).isBefore(dateOnly(DateTime.now()));

  String get horaireLabel => formatTimeRange(heureDebut, heureFin);
  String get classeName => affectation?.classeName ?? 'Classe';
  String get matiereName => affectation?.matiereName ?? 'Matière';
  String get enseignantName => affectation?.enseignantName ?? 'Enseignant';
  String? get classeId => affectation?.classeId;
  String? get matiereId => affectation?.matiereId;
  Matiere? get matiere => affectation?.matiere;

  factory Seance.fromMap(Map<String, dynamic> map) {
    final affectationMap = asMap(map['affectations_enseignement']);
    return Seance(
      id: asString(map['id']),
      affectationId: asString(map['affectation_id']),
      creneauId: asString(map['creneau_id']),
      dateSeance: asDate(map['date_seance']) ?? DateTime.now(),
      heureDebut: asString(map['heure_debut'], '08:00:00'),
      heureFin: asString(map['heure_fin'], '10:00:00'),
      statut: asString(map['statut'], kSeancePlanifiee),
      affectation:
          affectationMap == null ? null : Affectation.fromMap(affectationMap),
    );
  }
}
