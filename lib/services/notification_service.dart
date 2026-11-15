import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/attendance.dart';

class NotificationService {
  static SupabaseClient get _db => Supabase.instance.client;

  static Future<List<AppNotification>> list(String userId) async {
    final rows = await _db
        .from('notifications')
        .select()
        .eq('utilisateur_id', userId)
        .order('date_creation', ascending: false);
    return (rows as List)
        .map((row) => AppNotification.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  static Future<int> unreadCount(String userId) async {
    final rows = await _db
        .from('notifications')
        .select('id')
        .eq('utilisateur_id', userId)
        .eq('lu', false);
    return (rows as List).length;
  }

  static Future<void> markRead(String id) async {
    await _db.from('notifications').update({'lu': true}).eq('id', id);
  }

  static Future<void> markAllRead(String userId) async {
    await _db
        .from('notifications')
        .update({'lu': true})
        .eq('utilisateur_id', userId)
        .eq('lu', false);
  }
}
