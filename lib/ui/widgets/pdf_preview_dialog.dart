import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import 'package:pos_offline_desktop/core/theme/madar_colors.dart';

/// Shared in-app interactive PDF preview dialog used across all MADAR ERP
/// reports, statements, and printable lists.
class PdfPreviewDialog extends StatefulWidget {
  const PdfPreviewDialog({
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

  static GlobalKey<NavigatorState>? _navigatorKey;

  /// Test hook overriding OS file save picker behavior (returning `null`
  /// simulates user cancellation; throwing simulates unavailable picker).
  @visibleForTesting
  static Future<String?> Function({String? dialogTitle, String? fileName})?
      saveFilePickerOverride;

  /// Sanitizes a proposed PDF file name for Windows/desktop filesystems
  /// and guarantees a `.pdf` extension.
  static String sanitizeFileName(String rawName) {
    var trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      return 'report.pdf';
    }
    if (trimmed.toLowerCase().endsWith('.pdf')) {
      trimmed = trimmed.substring(0, trimmed.length - 4);
    }
    var cleanStem = trimmed
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')
        .replaceAll(RegExp(r'[.\s]+$'), '')
        .trim();
    if (cleanStem.isEmpty) {
      cleanStem = 'report';
    }
    return '$cleanStem.pdf';
  }

  /// Registers the active application router navigator key so static/service
  /// exporters can present the in-app preview dialog without needing a caller context.
  static void registerNavigatorKey(GlobalKey<NavigatorState> key) {
    _navigatorKey = key;
  }

  static void unregisterNavigatorKey(GlobalKey<NavigatorState> key) {
    if (identical(_navigatorKey, key)) {
      _navigatorKey = null;
    }
  }

  static BuildContext? _resolveContext(BuildContext? context) {
    if (context != null &&
        context.mounted &&
        Navigator.maybeOf(context, rootNavigator: true) != null) {
      return context;
    }
    final navContext = _navigatorKey?.currentState != null
        ? _navigatorKey?.currentContext
        : null;
    if (navContext != null &&
        navContext.mounted &&
        Navigator.maybeOf(navContext, rootNavigator: true) != null) {
      return navContext;
    }
    return null;
  }

  /// Presents the in-app [PdfPreviewDialog] when a [Navigator] is active
  /// (either via [context] or the registered app router key), falling back
  /// cleanly to [Printing.layoutPdf] in headless test environments.
  static Future<void> presentPdf({
    BuildContext? context,
    required String title,
    required String fileName,
    required Future<Uint8List> Function(PdfPageFormat format) buildPdf,
    PdfPageFormat initialPageFormat = PdfPageFormat.a4,
  }) async {
    final normalizedName = sanitizeFileName(fileName);
    final effectiveContext = _resolveContext(context);
    if (effectiveContext != null) {
      await show(
        effectiveContext,
        title: title,
        fileName: normalizedName,
        buildPdf: buildPdf,
        initialPageFormat: initialPageFormat,
      );
      return;
    }
    await Printing.layoutPdf(onLayout: buildPdf, name: normalizedName);
  }

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String fileName,
    required Future<Uint8List> Function(PdfPageFormat format) buildPdf,
    PdfPageFormat initialPageFormat = PdfPageFormat.a4,
  }) {
    final safeName = sanitizeFileName(fileName);
    return showDialog<void>(
      context: context,
      builder: (_) => PdfPreviewDialog(
        title: title,
        fileName: safeName,
        buildPdf: buildPdf,
        initialPageFormat: initialPageFormat,
      ),
    );
  }

  @override
  State<PdfPreviewDialog> createState() => _PdfPreviewDialogState();
}

class _PdfPreviewDialogState extends State<PdfPreviewDialog> {
  static final Map<String, PdfPageFormat> _pageFormats = <String, PdfPageFormat>{
    'A4': PdfPageFormat.a4,
    'A3': PdfPageFormat.a3,
    'Letter': PdfPageFormat.letter,
  };

  late PdfPageFormat _currentFormat = widget.initialPageFormat;
  bool _saving = false;

  Future<void> _saveToFile() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final safeName = PdfPreviewDialog.sanitizeFileName(widget.fileName);
      final bytes = await widget.buildPdf(_currentFormat);
      String? outputPath;
      var pickerAvailable = true;
      try {
        outputPath = PdfPreviewDialog.saveFilePickerOverride != null
            ? await PdfPreviewDialog.saveFilePickerOverride!(
                dialogTitle: 'حفظ ملف PDF',
                fileName: safeName,
              )
            : await FilePicker.platform.saveFile(
                dialogTitle: 'حفظ ملف PDF',
                fileName: safeName,
                type: FileType.custom,
                allowedExtensions: const ['pdf'],
              );
      } catch (_) {
        pickerAvailable = false;
      }
      if (outputPath == null) {
        // Respect explicit user cancellation when the OS save dialog succeeded.
        if (pickerAvailable) {
          return;
        }
        outputPath = p.join(
          (await getApplicationDocumentsDirectory()).path,
          safeName,
        );
      }
      await File(outputPath).writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم حفظ الملف: $outputPath'),
          backgroundColor: MadarColors.success,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر حفظ PDF: $error'),
          backgroundColor: MadarColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final isNarrow = screen.width < 600;
    return Dialog(
      backgroundColor: context.bgCard,
      insetPadding: EdgeInsets.all(isNarrow ? 8 : 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: context.borderColor),
      ),
      child: SizedBox(
        width: math.min(1080.0, screen.width - (isNarrow ? 16 : 48)),
        height: math.min(820.0, screen.height - (isNarrow ? 32 : 64)),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: context.bgSurface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(14),
                ),
                border: Border(
                  bottom: BorderSide(color: context.borderColor),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.picture_as_pdf_outlined,
                    color: context.primaryColor,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _saveToFile,
                    icon: const Icon(Icons.save_alt, size: 17),
                    label: const Text('حفظ PDF'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.primaryColor,
                      side: BorderSide(color: context.borderColor),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'إغلاق',
                    icon: Icon(Icons.close, color: context.textSecondary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(14),
                ),
                child: PdfPreview(
                  build: (format) {
                    _currentFormat = format;
                    return widget.buildPdf(format);
                  },
                  onPageFormatChanged: (format) => _currentFormat = format,
                  initialPageFormat: widget.initialPageFormat,
                  pageFormats: _pageFormats,
                  allowPrinting: true,
                  allowSharing: true,
                  canChangePageFormat: true,
                  canChangeOrientation: true,
                  canDebug: false,
                  pdfFileName: widget.fileName,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
