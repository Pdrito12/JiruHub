/// Comparación simple de versiones tipo `v0.1.4`, `0.1.3-beta` o `vv0.0.1`.
class VersionUtils {
  static List<int> parse(String value) {
    final cleaned = value
        .replaceFirst(RegExp(r'^v+'), '')
        .split('+')
        .first
        .split('-')
        .first
        .split('.')
        .map(
            (part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    return cleaned.isEmpty ? [0] : cleaned;
  }

  /// True cuando [candidate] es mayor que [current].
  static bool isNewer(String candidate, String current) {
    final a = parse(candidate);
    final b = parse(current);
    final length = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < length; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  /// Limpia prefijos duplicados como `vv0.0.1` → `v0.0.1`.
  static String clean(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return trimmed;
    if (RegExp(r'^v+').hasMatch(trimmed)) {
      return 'v${trimmed.replaceFirst(RegExp(r'^v+'), '')}';
    }
    return trimmed;
  }
}
