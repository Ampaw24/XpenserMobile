import 'dart:typed_data';

import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

/// A rendered report ready to hand to the platform.
class ReportDocument {
  const ReportDocument({
    required this.bytes,
    required this.fileName,
    required this.subject,
    required this.body,
  });

  final Uint8List bytes;
  final String fileName;
  final String subject;
  final String body;
}

/// Sends a [ReportDocument] through the device's mail, share and print UIs.
/// Nothing leaves the device except through apps the user picks.
class ReportDeliveryService {
  const ReportDeliveryService();

  /// Opens the mail composer with the PDF attached. Returns false when no
  /// mail app can take an attachment, so the caller can offer another route.
  Future<bool> email(ReportDocument document) async {
    try {
      await FlutterEmailSender.send(
        Email(
          subject: document.subject,
          body: document.body,
          attachments: [
            EmailAttachment.data(
              document.bytes,
              fileName: document.fileName,
              mimeType: 'application/pdf',
            ),
          ],
        ),
      );
      return true;
    } on FlutterEmailSenderNotAvailableException {
      return false;
    } on FlutterEmailSenderUnsupportedFeatureException {
      return false;
    }
  }

  Future<void> share(ReportDocument document) => Printing.sharePdf(
    bytes: document.bytes,
    filename: document.fileName,
    subject: document.subject,
    body: document.body,
  );

  Future<void> preview(ReportDocument document) => Printing.layoutPdf(
    name: document.fileName,
    onLayout: (_) async => document.bytes,
  );
}

final reportDeliveryServiceProvider = Provider<ReportDeliveryService>(
  (_) => const ReportDeliveryService(),
);
