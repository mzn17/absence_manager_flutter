const String kRoleAdmin = 'admin';
const String kRoleEnseignant = 'enseignant';
const String kRoleEtudiant = 'etudiant';

const String kSemestrePrepare = 'prepare';
const String kSemestreActif = 'actif';
const String kSemestreCloture = 'cloture';

const String kSeancePlanifiee = 'planifiee';
const String kSeanceClose = 'close';

const String kPresencePresent = 'present';
const String kPresenceAbsent = 'absent';

const String kJustificatifEnAttente = 'en_attente';
const String kJustificatifAccepte = 'accepte';
const String kJustificatifRefuse = 'refuse';

const Map<int, String> kWeekdays = {
  1: 'Lundi',
  2: 'Mardi',
  3: 'Mercredi',
  4: 'Jeudi',
  5: 'Vendredi',
  6: 'Samedi',
  7: 'Dimanche',
};

const Map<String, String> kRoleLabels = {
  kRoleAdmin: 'Administrateur',
  kRoleEnseignant: 'Enseignant',
  kRoleEtudiant: 'Étudiant',
};

const Map<String, String> kSemestreStatusLabels = {
  kSemestrePrepare: 'En préparation',
  kSemestreActif: 'Actif',
  kSemestreCloture: 'Clôturé',
};

const Map<String, String> kPresenceLabels = {
  kPresencePresent: 'Présent',
  kPresenceAbsent: 'Absent',
};

const Map<String, String> kJustificatifStatusLabels = {
  kJustificatifEnAttente: 'En attente',
  kJustificatifAccepte: 'Accepté',
  kJustificatifRefuse: 'Refusé',
};

String roleLabel(String? role) => kRoleLabels[role] ?? role ?? '—';
