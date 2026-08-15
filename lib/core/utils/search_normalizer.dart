/// Centralized phonetic search normalizer for multilingual queries.
///
/// Converts any text — Russian/Uzbek Cyrillic, Uzbek Latin, or informal
/// Latin transliterations — to a shared phonetic key so that queries and
/// marker text are always comparable with a plain [String.contains] check.
///
/// Usage:
/// ```dart
/// final markerKey = SearchNormalizer.toKey(marker.title);
/// final queryTokens = SearchNormalizer.tokenize(userQuery);
/// final matches = queryTokens.every((t) => markerKey.contains(t));
/// ```
///
/// Design goals:
/// - Bidirectional: "тренер" and "trener" produce the same key.
/// - Uzbek-aware: "ы" is heard as "i" by Uzbek speakers, so both map to "i".
/// - One place to update: no scattered transliteration tables in blocs/widgets.
class SearchNormalizer {
  SearchNormalizer._();

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Converts [text] to a phonetic search key.
  ///
  /// Both the indexed text and the user query must go through this method
  /// before comparison.
  static String toKey(String text) {
    if (text.isEmpty) return '';
    var s = text.toLowerCase();
    s = _applyCyrillicMap(s);
    s = _normalizeLatin(s);
    s = _collapseRepeated(s);
    return s;
  }

  /// Splits [text] into individual word keys (length ≥ 2) suitable for
  /// token-by-token matching.
  static List<String> tokenize(String text) {
    return text
        .split(RegExp(r'\s+'))
        .map(toKey)
        .where((k) => k.length >= 2)
        .toList(growable: false);
  }

  /// Returns true if [markerKey] (result of [toKey]) satisfies [queryTokens]
  /// (result of [tokenize]).
  ///
  /// Matching strategy:
  /// - ALL tokens must appear in the marker key (AND logic) for multi-word
  ///   queries — this matches natural search intent ("фитнес тренер" requires
  ///   both words).
  /// - Each token is matched as a prefix (last char dropped for tokens > 4
  ///   chars) to absorb small suffix differences like "bolnitsya"/"bolnitsa".
  static bool matchesAll(String markerKey, List<String> queryTokens) {
    if (queryTokens.isEmpty) return false;
    return queryTokens.every((token) => _tokenHit(markerKey, token));
  }

  /// Like [matchesAll] but uses OR logic — at least one token must match.
  /// Useful for proactive AI suggestion scanning.
  static bool matchesAny(String markerKey, List<String> queryTokens) {
    if (queryTokens.isEmpty) return false;
    return queryTokens.any((token) => _tokenHit(markerKey, token));
  }

  /// Score of how well [markerKey] matches [queryTokens].
  /// Higher = better match. Returns 0 if no token matches.
  static int score(String markerKey, List<String> queryTokens) {
    var s = 0;
    for (final token in queryTokens) {
      if (token.length < 2) continue;
      if (markerKey.contains(token)) {
        s += 80; // exact token hit
      } else if (token.length > 4 &&
          markerKey.contains(token.substring(0, token.length - 1))) {
        s += 50; // prefix hit
      }
    }
    return s;
  }

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  static bool _tokenHit(String key, String token) {
    if (key.contains(token)) return true;
    // Prefix tolerance: drop last char to absorb suffix differences
    // e.g. "bolnicia" (from "bolnitsya") vs "bolnica" (from "больница")
    if (token.length > 4) {
      return key.contains(token.substring(0, token.length - 1));
    }
    return false;
  }

  static String _applyCyrillicMap(String s) {
    final buf = StringBuffer();
    for (final ch in s.runes) {
      final char = String.fromCharCode(ch);
      buf.write(_cyrMap[char] ?? char);
    }
    return buf.toString();
  }

  static String _normalizeLatin(String s) {
    // Multi-char clusters → canonical forms (order matters: longest first)
    s = s.replaceAll('shch', 'sh'); // щ / shch → sh
    s = s.replaceAll('sch', 'sh');
    s = s.replaceAll('tch', 'ch');
    s = s.replaceAll('kh', 'h'); // х / kh → h
    // y ↔ i unification
    // This is the KEY fix for Uzbek transcription: Uzbek speakers hear
    // Russian "ы" as "i" (e.g. "опытный" → they write "opitniy", not "opytnyy").
    // Mapping y→i on both sides makes them produce the same phonetic key.
    s = s.replaceAll('y', 'i');
    // Strip apostrophes used as soft-sign surrogates in Uzbek Latin (o', g')
    s = s.replaceAll("'", '');
    s = s.replaceAll('`', '');
    return s;
  }

  /// Collapses consecutive identical characters: "opitni**i**" → "opitni".
  static String _collapseRepeated(String s) {
    return s.replaceAllMapped(
      RegExp(r'(.)\1+'),
      (m) => m.group(1)!,
    );
  }

  // ---------------------------------------------------------------------------
  // Cyrillic → Latin map
  // Covers: Russian, Uzbek Cyrillic, and common loanword characters.
  // ---------------------------------------------------------------------------
  static const _cyrMap = <String, String>{
    // Russian Cyrillic
    'а': 'a',
    'б': 'b',
    'в': 'v',
    'г': 'g',
    'д': 'd',
    'е': 'e',
    'ё': 'e', // ё → e (collapsed with е for matching)
    'ж': 'zh',
    'з': 'z',
    'и': 'i',
    'й': 'i', // й → i (same as и after y→i normalization)
    'к': 'k',
    'л': 'l',
    'м': 'm',
    'н': 'n',
    'о': 'o',
    'п': 'p',
    'р': 'r',
    'с': 's',
    'т': 't',
    'у': 'u',
    'ф': 'f',
    'х': 'kh', // → h after kh→h normalization
    'ц': 'ts',
    'ч': 'ch',
    'ш': 'sh',
    'щ': 'shch', // → sh after shch→sh normalization
    'ъ': '', // hard sign → skip
    'ы': 'i', // ы → i directly (Uzbek-aware)
    'ь': '', // soft sign → skip
    'э': 'e',
    'ю': 'u', // ю/yu → u (after y→i the leading y disappears anyway)
    'я': 'a', // я/ya → a (rough but good for search purposes)
    // Uzbek-specific Cyrillic
    'ғ': 'g', // ғ (gh)
    'қ': 'k', // қ (q)
    'ҳ': 'h', // ҳ (h)
    'ў': 'o', // ў (o with breve)
    'ү': 'u', // ү
    'ң': 'n', // ң (ng)
    // Digits and Latin pass through unchanged (handled by fallback in _applyCyrillicMap)
  };
}
