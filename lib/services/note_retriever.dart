class NoteRetriever {
  NoteRetriever._();

  static const _stopWords = {
    'a', 'an', 'the', 'and', 'or', 'but', 'of', 'to', 'in', 'on', 'at', 'for', 'by', 'with',
    'is', 'are', 'was', 'were', 'be', 'been', 'being', 'it', 'its', 'this', 'that', 'these',
    'those', 'as', 'from', 'which', 'what', 'who', 'whom', 'when', 'where', 'why', 'how',
    'can', 'could', 'should', 'would', 'will', 'does', 'do', 'did', 'has', 'have', 'had',
    'not', 'no', 'yes', 'if', 'then', 'than', 'so', 'such', 'into', 'about', 'following',
    'true', 'false', 'best', 'describes', 'statement', 'correct', 'page',
  };

  static List<String> topPassages(
    String notes,
    String query, {
    String? mustInclude,
    int k = 3,
  }) {
    final passages = _split(notes);
    if (passages.isEmpty) return const [];

    final queryTokens = _tokens(query);
    final quote = mustInclude == null ? '' : _normalise(mustInclude);

    final scored = <(int, double)>[];
    for (var i = 0; i < passages.length; i++) {
      final tokens = _tokens(passages[i]);
      var score = tokens.intersection(queryTokens).length.toDouble();
      if (quote.isNotEmpty && _normalise(passages[i]).contains(quote)) score += 100;
      if (score > 0) scored.add((i, score));
    }

    scored.sort((a, b) => b.$2.compareTo(a.$2));
    final chosen = scored.take(k).map((e) => e.$1).toList()..sort();
    return chosen.map((i) => passages[i]).toList();
  }

  static List<String> _split(String notes) {
    final raw = notes
        .replaceAll(RegExp(r'^\[Page \d+\]\s*$', multiLine: true), '')
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    final merged = <String>[];
    var buffer = '';
    for (final p in raw) {
      buffer = buffer.isEmpty ? p : '$buffer\n$p';
      if (buffer.length >= 120) {
        merged.add(buffer);
        buffer = '';
      }
    }
    if (buffer.isNotEmpty) merged.add(buffer);

    return merged.map((p) => p.length > 900 ? '${p.substring(0, 900)}…' : p).toList();
  }

  static Set<String> _tokens(String text) => _normalise(text)
      .split(' ')
      .where((w) => w.length > 2 && !_stopWords.contains(w))
      .toSet();

  static String _normalise(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}
