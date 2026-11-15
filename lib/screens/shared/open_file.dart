import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/utils.dart';
import '../../models/attendance.dart';
import '../../services/justification_service.dart';

Future<void> openJustificatifFile(
  BuildContext context,
  Justificatif justificatif,
) async {
  try {
    final url = await JustificationService.fileUrl(justificatif);
    if (url == null) {
      if (context.mounted) {
        showError(context, Exception('Aucun fichier joint.'));
      }
      return;
    }
    final launched = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      showError(context, Exception('Impossible d’ouvrir le fichier.'));
    }
  } catch (error) {
    if (context.mounted) showError(context, error);
  }
}
