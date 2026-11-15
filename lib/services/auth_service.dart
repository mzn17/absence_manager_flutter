import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants.dart';
import '../core/supabase_config.dart';
import '../models/people.dart';

class AuthService {
  static SupabaseClient get _db => Supabase.instance.client;

  static User? get currentUser => _db.auth.currentUser;
  static Stream<AuthState> get authChanges => _db.auth.onAuthStateChange;

  static Future<AppProfile?> fetchProfile([String? userId]) async {
    final id = userId ?? currentUser?.id;
    if (id == null) return null;
    final data = await _db
        .from('profiles')
        .select()
        .eq('id', id)
        .maybeSingle();
    if (data == null) return null;
    return AppProfile.fromMap(data);
  }

  static Future<void> signIn(String email, String password) async {
    await _db.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  static Future<void> signOut() async {
    await _db.auth.signOut();
  }

  static Future<void> updateProfile({
    required String id,
    required String nom,
    required String prenom,
  }) async {
    await _db.from('profiles').update({
      'nom': nom.trim(),
      'prenom': prenom.trim(),
    }).eq('id', id);
  }

  /// Crée un compte Supabase Auth sans perdre la session de l'administrateur.
  ///
  /// Le profil est créé automatiquement par le trigger SQL
  /// `handle_new_user`. Le rôle est ensuite mis à jour par l'admin, ce qui
  /// évite qu'un utilisateur puisse se créer un compte administrateur.
  static Future<AppProfile> createAccount({
    required String email,
    required String password,
    required String nom,
    required String prenom,
    required String role,
  }) async {
    final existing = await _db
        .from('profiles')
        .select('id')
        .eq('email', email.trim().toLowerCase())
        .maybeSingle();
    if (existing != null) {
      throw Exception('Un compte utilise déjà cette adresse email.');
    }

    final client = SupabaseClient(
      SupabaseConfig.url,
      SupabaseConfig.publishableKey,
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
        autoRefreshToken: false,
      ),
    );

    final response = await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'nom': nom.trim(),
        'prenom': prenom.trim(),
      },
    );

    final user = response.user;
    if (user == null) {
      throw Exception('Impossible de créer le compte.');
    }

    // Le client temporaire ne doit pas remplacer la session de l'admin.
    if (response.session != null) {
      await client.auth.signOut();
    }

    AppProfile? profile;
    for (var attempt = 0; attempt < 6 && profile == null; attempt++) {
      profile = await fetchProfile(user.id);
      if (profile == null) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }

    profile ??= AppProfile(
      id: user.id,
      nom: nom.trim(),
      prenom: prenom.trim(),
      email: email.trim().toLowerCase(),
      role: kRoleEtudiant,
    );

    if (profile.role != role) {
      await _db.from('profiles').update({'role': role}).eq('id', user.id);
      profile = AppProfile(
        id: profile.id,
        nom: profile.nom,
        prenom: profile.prenom,
        email: profile.email,
        role: role,
      );
    }

    return profile;
  }
}
