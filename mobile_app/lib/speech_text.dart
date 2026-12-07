// Helpers that make result text easy for a text-to-speech voice to read.

/// Removes what a voice reads badly: scientific names in brackets (Hindi/Marathi only), other brackets,
/// slashes, semicolons and long dashes.
String cleanForSpeech(String s, String lang) {
  var t = s;
  if (lang != 'en') {
    // e.g. "फफूंद (Venturia inaequalis)": a Hindi or Marathi voice cannot say the Latin name well
    t = t.replaceAll(RegExp(r'\s*\((?=[^)]*[A-Za-z])[^)]*\)'), '');
  }
  t = t
      .replaceAll(RegExp(r'\s*;\s*'), '. ')
      .replaceAll(RegExp(r'\s*/\s*'), ', ')
      .replaceAll(RegExp(r'\s*[–—]\s*'), ', ')
      .replaceAll(RegExp(r'\s*[()]\s*'), ', ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'\s+,'), ',')
      .replaceAll(RegExp(r',(\s*,)+'), ',')
      .replaceAllMapped(RegExp(r',\s*([.!?।])'), (m) => m[1]!)
      .trim();
  if (t.startsWith(',')) t = t.substring(1).trim();
  return t;
}

/// One sentence for the voice (English and Marathi): cleaned and always ending with a full stop, so the voice pauses.
String speechSentence(String s, String lang) {
  var t = cleanForSpeech(s, lang);
  if (t.isEmpty) return '';
  t = t.replaceAll(RegExp(r',\s*$'), '');
  if (!RegExp(r'[.!?।]$').hasMatch(t)) t = '$t.';
  return t;
}

/// One phrase for the voice (Hindi): no full stops, because the Hindi voice pauses far too long at each one.
String speechPhrase(String s, String lang) {
  var t = cleanForSpeech(s, lang);
  t = t.replaceAll(RegExp(r'[.!?।]+\s+'), ', '); // sentence ends inside the text become commas
  return t.replaceAll(RegExp(r'[\s,.!?।]+$'), '');
}

/// Cuts a text into pieces the voice can start on quickly. A voice prepares a whole sentence before
/// it makes a sound, and Hindi is sent without full stops, so in one piece a long result takes
/// seconds to begin. The first piece is only the first phrase; the others hold a few phrases each.
List<String> speechChunks(String text, {int longest = 140}) {
  // cut only where a space follows, so numbers such as 2.5 stay whole
  final phrases = text.trim().split(RegExp(r'(?<=[,.!?।])\s+')).where((p) => p.isNotEmpty).toList();
  final pieces = <String>[];
  for (final phrase in phrases) {
    if (pieces.length > 1 && pieces.last.length + 1 + phrase.length <= longest) {
      pieces.last = '${pieces.last} $phrase';
    } else {
      pieces.add(phrase);
    }
  }
  return pieces;
}

/// Joins a list of texts (headline, advice items...) into one text to read aloud.
/// English and Marathi: sentences with full stops. Hindi: phrases separated by commas.
String joinSpeech(Iterable<String> parts, String lang) {
  if (lang == 'hi') {
    final p = parts.map((e) => speechPhrase(e, lang)).where((e) => e.isNotEmpty).toList();
    return p.isEmpty ? '' : '${p.join(', ')}.';
  }
  return parts.map((e) => speechSentence(e, lang)).where((e) => e.isNotEmpty).join(' ');
}
