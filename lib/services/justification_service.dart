import 'dart:typed_data';

import '../core/constants.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/attendance.dart';
import 'audit_service.dart';
import 'auth_service.dart';

class JustificationService {
  static SupabaseClient get _db => Supabase.instance.client;

  static const String _select =
      '*, presences(*, seances(*, affectations_enseignement(*, '
      'classes(*), matieres(*), semestres(*), enseignants(*, profiles(*)))), '
      'etudiants(*, profiles(*), classes(*)))';

  static Future<List<Justificatif>> forStudent(String etudiantId) async {
    final rows = await _db
        .from('justificatifs')
        .select(_select.replaceFirst('presences(', 'presences!inner('))
        .eq('presences.etudiant_id', etudiantId)
        .order('date_soumission', ascending: false);
    return (rows as List)
        .map((row) => Justificatif.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  static Future<List<Justificatif>> forTeacher(String enseignantId) async {
    final rows = await _db
        .from('justificatifs')
        .select(_select)
        .order('date_soumission', ascending: false);
    final list = (rows as List)
        .map((row) => Justificatif.fromMap(row as Map<String, dynamic>))
        .toList();
    return list
        .where((item) => item.seance?.affectation?.enseignantId == enseignantId)
        .toList();
  }

  static Future<List<Justificatif>> all() async {
    final rows = await _db
        .from('justificatifs')
        .select(_select)
        .order('date_soumission', ascending: false);
    return (rows as List)
        .map((row) => Justificatif.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  /// Soumet un justificatif. Si un justificatif refusé existait déjà,
  /// il est remplacé par une nouvelle demande.
  static Future<void> submit({
    required String presenceId,
    required String motif,
    String? fileName,
    List<int>? fileBytes,
  }) async {
    final existing = await _db
        .from('justificatifs')
        .select('id, statut')
        .eq('presence_id', presenceId)
        .maybeSingle();

    if (existing != null &&
        existing['statut'] != kJustificatifRefuse) {
      throw Exception(
        existing['statut'] == kJustificatifAccepte
            ? 'Cette absence possède déjà un justificatif accepté.'
            : 'Un justificatif est déjà en attente pour cette absence.',
      );
    }

    String? path;
    if (fileBytes != null && fileBytes.isNotEmpty) {
      final user = AuthService.currentUser;
      if (user != null) {
        final safeName = (fileName ?? 'justificatif')
            .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
        path = '${user.id}/${DateTime.now().millisecondsSinceEpoch}_$safeName';
        await _db.storage.from('justificatifs').uploadBinary(
              path,
              Uint8List.fromList(fileBytes),
              fileOptions: const FileOptions(upsert: false),
            );
      }
    }

    if (existing != null) {
      await _db.from('justificatifs').update({
        'motif': motif.trim(),
        'fichier_url': path,
        'statut': kJustificatifEnAttente,
        'commentaire': null,
        'traite_par': null,
        'date_soumission': DateTime.now().toIso8601String(),
      }).eq('id', existing['id']);
    } else {
      await _db.from('justificatifs').insert({
        'presence_id': presenceId,
        'motif': motif.trim(),
        'fichier_url': path,
        'statut': kJustificatifEnAttente,
        'date_soumission': DateTime.now().toIso8601String(),
      });
    }

    await AuditService.log('Soumission d’un justificatif');
  }

  static Future<void> decide({
    required Justificatif justificatif,
    required String statut,
    String? commentaire,
  }) async {
    final user = AuthService.currentUser;
    await _db.from('justificatifs').update({
      'statut': statut,
      'commentaire': commentaire?.trim(),
      'traite_par': user?.id,
    }).eq('id', justificatif.id);
    await AuditService.log(
      statut == kJustificatifAccepte
          ? 'Justificatif accepté'
          : 'Justificatif refusé',
    );
  }

  /// Retourne une URL signée temporaire pour consulter le fichier.
  static Future<String?> fileUrl(Justificatif justificatif) async {
    final raw = justificatif.fichierUrl;
    if (raw == null || raw.trim().isEmpty) return null;
    if (raw.startsWith('http')) return raw;
    return _db.storage.from('justificatifs').createSignedUrl(raw, 3600);
  }

  static Future<int> pendingCountForTeacher(String enseignantId) async {
    final list = await forTeacher(enseignantId);
    return list
        .where((item) => item.statut == kJustificatifEnAttente)
        .length;
  }
}
