// Keeps the plant from being named twice in a result heading and in the spoken text.

/// Other words that disease names use for a plant.
const _aliases = {
  'bell pepper': ['pepper'],
  'citrus': ['lemon', 'नींबू', 'लिंबू'],
  // Marathi changes these stems: गहू to गव्हावरील, तुळस to तुळशीवरील, लसूण to लसणावरील.
  'wheat': ['गव्ह'],
  'basil': ['तुळश'],
  'garlic': ['लसण'],
};

/// The ways a plant name can appear: "Corn / maize" gives corn and maize.
Set<String> _forms(Iterable<String> plantNames) {
  final out = <String>{};
  for (final name in plantNames) {
    for (final part in name.split('/')) {
      final p = part.trim().toLowerCase();
      if (p.isEmpty) continue;
      out.add(p);
      out.addAll(_aliases[p] ?? const []);
    }
  }
  return out;
}

/// The disease name without a bracket that only repeats the plant: "Black spot (rose)" becomes "Black spot".
/// Brackets that say something else, such as "(HLB)", stay.
String headingName(String title, Iterable<String> plantNames) {
  final plants = _forms(plantNames);
  return title.replaceAllMapped(RegExp(r'\s*\(([^()]*)\)'), (m) {
    final keep = m[1]!.split(',').map((s) => s.trim()).where((s) => !plants.contains(s.toLowerCase())).toList();
    return keep.isEmpty ? '' : ' (${keep.join(', ')})';
  }).trim();
}

/// True when [text] already names the plant.
bool namesPlant(String text, Iterable<String> plantNames) {
  final t = text.toLowerCase();
  for (var p in _forms(plantNames)) {
    if (RegExp(r'[a-z]').hasMatch(p)) {
      if (RegExp('\\b${RegExp.escape(p)}\\b').hasMatch(t)) return true;
    } else {
      // Devanagari words change their ending, for example आंबा to आंब्यावरील and केला to केले
      p = p.replaceAll(RegExp('[ँंा-ौ]+\$'), '');
      if (p.length >= 2 && t.contains(p)) return true;
    }
  }
  return false;
}
