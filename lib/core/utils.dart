import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'constants.dart';

const List<String> _monthsShort = [
  'janv.',
  'févr.',
  'mars',
  'avr.',
  'mai',
  'juin',
  'juil.',
  'août',
  'sept.',
  'oct.',
  'nov.',
  'déc.',
];

const List<String> _monthsLong = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

String formatDate(DateTime date) =>
    '${date.day} ${_monthsShort[date.month - 1]} ${date.year}';

String formatDateLong(DateTime date) =>
    '${date.day} ${_monthsLong[date.month - 1]} ${date.year}';

String formatDateWithWeekday(DateTime date) =>
    '${weekdayLabel(date.weekday)} ${formatDate(date)}';

String formatTime(String? raw) {
  if (raw == null || raw.isEmpty) return '--:--';
  final parts = raw.split(':');
  if (parts.length < 2) return raw;
  return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
}

String formatTimeRange(String? start, String? end) =>
    '${formatTime(start)} – ${formatTime(end)}';

String weekdayLabel(int? weekday) => kWeekdays[weekday] ?? '—';

String dbDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String dbTime(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}:00';

TimeOfDay parseTimeOfDay(String? raw) {
  final parts = (raw ?? '08:00').split(':');
  final hour = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 8;
  final minute =
      int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
  return TimeOfDay(hour: hour, minute: minute);
}

/// Convertit "08:30:00" en minutes depuis minuit.
int timeToMinutes(String? raw) {
  if (raw == null || raw.isEmpty) return 0;
  final parts = raw.split(':');
  final hour = int.tryParse(parts[0]) ?? 0;
  final minute = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
  return hour * 60 + minute;
}

bool timeRangesOverlap(
  String? startA,
  String? endA,
  String? startB,
  String? endB,
) {
  final aStart = timeToMinutes(startA);
  final aEnd = timeToMinutes(endA);
  final bStart = timeToMinutes(startB);
  final bEnd = timeToMinutes(endB);
  return aStart < bEnd && bStart < aEnd;
}

DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

String fullName(String? prenom, String? nom) {
  final value = '${prenom ?? ''} ${nom ?? ''}'.trim();
  return value.isEmpty ? 'Utilisateur' : value;
}

String initials(String? prenom, String? nom) {
  final p = (prenom ?? '').trim();
  final n = (nom ?? '').trim();
  final first = p.isNotEmpty ? p[0] : '';
  final second = n.isNotEmpty ? n[0] : '';
  final value = '$first$second'.toUpperCase();
  return value.isEmpty ? '?' : value;
}

String statusLabel(String? status) {
  if (status == null) return '—';
  return kSemestreStatusLabels[status] ??
      kPresenceLabels[status] ??
      kJustificatifStatusLabels[status] ??
      (status == kSeancePlanifiee ? 'Planifiée' : null) ??
      (status == kSeanceClose ? 'Clôturée' : null) ??
      status;
}

String errorMessage(Object error) {
  if (error is AuthException) return _authErrorMessage(error);
  if (error is PostgrestException) {
    if (error.code == '23505') {
      return 'Cet enregistrement existe déjà.';
    }
    if (error.code == '23503') {
      return 'Impossible : cet élément est utilisé ailleurs.';
    }
    return error.message;
  }
  if (error is StorageException) return error.message;
  return error.toString().replaceFirst('Exception: ', '');
}

String _authErrorMessage(AuthException error) {
  final code = error.code ?? '';
  final message = error.message.toLowerCase();

  if (code == 'email_not_confirmed' || message.contains('email not confirmed')) {
    return 'Adresse email non confirmée. Demandez à l’administrateur de '
        'confirmer votre compte dans Supabase (Authentication > Users).';
  }
  if (message.contains('invalid login credentials')) {
    return 'Adresse email ou mot de passe incorrect.';
  }
  if (code == 'over_email_send_rate_limit' || message.contains('rate limit')) {
    return 'Trop de tentatives. Réessayez dans quelques minutes.';
  }
  if (code == 'user_not_found') {
    return 'Aucun compte ne correspond à cette adresse email.';
  }
  return error.message;
}

void showError(BuildContext context, Object error) {
  if (!context.mounted) return;
  final msg = errorMessage(error);
  // Log to console for debugging
  print('Error: $msg');
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg),
      backgroundColor: Colors.red.shade700,
      behavior: SnackBarBehavior.floating,
    ),
  );
}


void showSuccess(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

String? requiredText(String? value) {
  if (value == null || value.trim().isEmpty) return 'Champ obligatoire';
  return null;
}

String? emailValidator(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Champ obligatoire';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
    return 'Adresse email invalide';
  }
  return null;
}

String? passwordValidator(String? value) {
  if (value == null || value.isEmpty) return 'Champ obligatoire';
  if (value.length < 6) return '6 caractères minimum';
  return null;
}
