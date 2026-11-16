import 'package:supabase_flutter/supabase_flutter.dart';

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

  /// Crée un compte (Auth + profil + rôle) sans toucher à la session admin.
  ///
  /// Tout se fait dans la fonction SQL `admin_create_user` (voir
  /// `supabase/schema.sql`) car `auth.signUp()` ne peut pas être utilisé :
  /// sur le web, Supabase diffuse les événements d'authentification à tous
  /// les clients de la page, ce qui remplace la session de l'administrateur
  /// par celle du compte en cours de création (l'admin est déconnecté et les
  /// requêtes suivantes partent sans jeton → erreur 401).
  static Future<AppProfile> createAccount({
    required String email,
    required String password,
    required String nom,
    required String prenom,
    required String role,
  }) async {
    try {
      final data = await _db.rpc(
        'admin_create_user',
        params: {
          'p_email': email.trim(),
          'p_password': password,
          'p_nom': nom.trim(),
          'p_prenom': prenom.trim(),
          'p_role': role,
        },
      );
      return AppProfile.fromMap(Map<String, dynamic>.from(data as Map));
    } on PostgrestException catch (error) {
      throw Exception(_accountErrorMessage(error));
    }
  }

  /// Traduit les erreurs de `admin_create_user` en message lisible.
  static String _accountErrorMessage(PostgrestException error) {
    final message = error.message;
    if (error.code == 'PGRST202' ||
        error.code == '42883' ||
        message.contains('admin_create_user')) {
      return 'La fonction SQL « admin_create_user » est absente de votre '
          'projet Supabase : exécutez la fin de supabase/schema.sql dans '
          'l’éditeur SQL de Supabase, puis réessayez.';
    }
    return message;
  }
}
