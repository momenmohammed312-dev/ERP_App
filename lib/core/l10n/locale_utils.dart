/// Utilities for canonical numeric input parsing and bidirectional (Bidi)
/// script isolation across Arabic (RTL) and English (LTR) interfaces.
library;

const String _lri = '\u2066';
const String _rli = '\u2067';
const String _pdi = '\u2069';

/// Normalizes Eastern-Arabic (`٠-٩`), Persian (`۰-۹`) digits and Arabic
/// decimal/grouping separators (`٫` / `٬`) into ASCII equivalents before
/// parsing or persistence.
String normalizeToAscii(String input) {
  if (input.isEmpty) return input;
  final sb = StringBuffer();
  for (final rune in input.runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      sb.writeCharCode(0x30 + (rune - 0x0660));
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      sb.writeCharCode(0x30 + (rune - 0x06F0));
    } else if (rune == 0x066B) {
      sb.write('.');
    } else if (rune == 0x066C) {
      continue;
    } else {
      sb.writeCharCode(rune);
    }
  }
  return sb.toString();
}

/// Wraps known LTR runs (phone numbers, barcodes, invoice IDs, emails) in
/// Left-To-Right Isolate (`U+2066`..`U+2069`) for safe display inside RTL text.
String isolateLtr(String run) => run.isEmpty ? run : '$_lri$run$_pdi';

/// Wraps known RTL runs in Right-To-Left Isolate (`U+2067`..`U+2069`) for safe
/// display inside LTR text.
String isolateRtl(String run) => run.isEmpty ? run : '$_rli$run$_pdi';

/// Removes directional isolate characters (`U+2066`..`U+2069`) before search,
/// storage, or export.
String stripBidiIsolates(String input) {
  if (input.isEmpty) return input;
  return input.replaceAll(RegExp(r'[\u2066-\u2069]'), '');
}
