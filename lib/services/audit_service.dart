import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_service.dart';

class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.action,
    this.details,
    this.dateAction,
    this.userName,
  });

  final String id;
  final String action;
  final String? details;
  final DateTime? dateAction;
  final String? userName;

  factory AuditEntry.fromMap(Map<String, dynamic> map) {
    final profile = map['profiles'];
    String? name;
    if (profile is Map<String, dynamic>) {
      final prenom = profile['prenom']?.toString().trim() ?? '';
      final nom = profile['nom']?.toString().trim() ?? '';
      final value = '$prenom $nom'.trim();
      if (value.isNotEmpty) name = value;
    }
    return AuditEntry(
      id: map['id']?.toString() ?? '',
      action: map['action']?.toString() ?? '',
      details: map['details']?.toString(),
      dateAction: DateTime.tryParse(
        map['date_action']?.toString() ?? '',
      )?.toLocal(),
      userName: name,
    );
  }
}

class AuditService {
  static SupabaseClient get _db => Supabase.instance.client;

  /// Journalise une action importante sans bloquer l'action principale.
  static Future<void> log(String action, [String? details]) async {
    final user = AuthService.currentUser;
    if (user == null) return;
    try {
      await _db.from('historique').insert({
        'utilisateur_id': user.id,
        'action': action,
        'details': details,
      });
    } catch (_) {
      // L'historique ne doit jamais empêcher le fonctionnement de l'app.
    }
  }

  static Future<List<AuditEntry>> recent({int limit = 100}) async {
    final rows = await _db
        .from('historique')
        .select('*, profiles(nom, prenom)')
        .order('date_action', ascending: false)
        .limit(limit);
    return (rows as List)
        .map((row) => AuditEntry.fromMap(row as Map<String, dynamic>))
        .toList();
  }
}
