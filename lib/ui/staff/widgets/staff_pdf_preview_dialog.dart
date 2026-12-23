import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';

import 'package:pos_offline_desktop/ui/widgets/pdf_preview_dialog.dart';

export 'package:pos_offline_desktop/ui/widgets/pdf_preview_dialog.dart';

class StaffPdfPreviewDialog extends StatelessWidget {
  const StaffPdfPreviewDialog({
    super.key,
    required this.title,
    required this.fileName,
    required this.buildPdf,
    this.initialPageFormat = PdfPageFormat.a4,
  });

  final String title;
  final String fileName;
  final Future<Uint8List> Function(PdfPageFormat format) buildPdf;
  final PdfPageFormat initialPageFormat;

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String fileName,
    required Future<Uint8List> Function(PdfPageFormat format) buildPdf,
    PdfPageFormat initialPageFormat = PdfPageFormat.a4,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => StaffPdfPreviewDialog(
        title: title,
        fileName: fileName,
        buildPdf: buildPdf,
        initialPageFormat: initialPageFormat,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PdfPreviewDialog(
      title: title,
      fileName: fileName,
      buildPdf: buildPdf,
      initialPageFormat: initialPageFormat,
    );
  }
}
