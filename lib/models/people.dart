import '../core/utils.dart';
import 'parsing.dart';

class AppProfile {
  const AppProfile({
    required this.id,
    required this.nom,
    required this.prenom,
    required this.email,
    required this.role,
  });

  final String id;
  final String nom;
  final String prenom;
  final String email;
  final String role;

  String get fullName => fullNameOf;
  String get fullNameOf => '${prenom.trim()} ${nom.trim()}'.trim();
  String get initialsText => initials(prenom, nom);

  factory AppProfile.fromMap(Map<String, dynamic> map) {
    return AppProfile(
      id: asString(map['id']),
      nom: asString(map['nom']),
      prenom: asString(map['prenom']),
      email: asString(map['email']),
      role: asString(map['role'], 'etudiant'),
    );
  }
}

class Classe {
  const Classe({
    required this.id,
    required this.nom,
    required this.niveau,
  });

  final String id;
  final String nom;
  final String niveau;

  String get displayName => niveau.isEmpty ? nom : '$nom · $niveau';

  factory Classe.fromMap(Map<String, dynamic> map) {
    return Classe(
      id: asString(map['id']),
      nom: asString(map['nom']),
      niveau: asString(map['niveau']),
    );
  }
}

class Enseignant {
  const Enseignant({
    required this.id,
    required this.profileId,
    this.profile,
  });

  final String id;
  final String profileId;
  final AppProfile? profile;

  String get name => profile?.fullNameOf ?? 'Enseignant';
  String get email => profile?.email ?? '';

  factory Enseignant.fromMap(Map<String, dynamic> map) {
    final profileMap = asMap(map['profiles']);
    return Enseignant(
      id: asString(map['id']),
      profileId: asString(map['profile_id']),
      profile: profileMap == null ? null : AppProfile.fromMap(profileMap),
    );
  }
}

class Etudiant {
  const Etudiant({
    required this.id,
    required this.profileId,
    required this.numeroEtudiant,
    this.classeId,
    this.profile,
    this.classe,
  });

  final String id;
  final String profileId;
  final String numeroEtudiant;
  final String? classeId;
  final AppProfile? profile;
  final Classe? classe;

  String get name => profile?.fullNameOf ?? 'Étudiant';
  String get email => profile?.email ?? '';

  factory Etudiant.fromMap(Map<String, dynamic> map) {
    final profileMap = asMap(map['profiles']);
    final classeMap = asMap(map['classes']);
    return Etudiant(
      id: asString(map['id']),
      profileId: asString(map['profile_id']),
      numeroEtudiant: asString(map['numero_etudiant']),
      classeId: map['classe_id']?.toString(),
      profile: profileMap == null ? null : AppProfile.fromMap(profileMap),
      classe: classeMap == null ? null : Classe.fromMap(classeMap),
    );
  }
}
