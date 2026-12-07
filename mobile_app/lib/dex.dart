import 'models.dart';

/// What the Leaf-dex has collected: each condition with the newest scan that showed it.
/// Only sure results count, and not those the user marked as wrong.
Map<String, ScanRecord> foundInScans(Iterable<ScanRecord> newestFirst, Knowledge kb) {
  final found = <String, ScanRecord>{};
  for (final r in newestFirst) {
    final c = r.top.first;
    if (c.confidence < kSureConfidence || r.feedback == 'no') continue;
    final kind = kb.of(c.id).kind;
    if (kind != 'disease' && kind != 'healthy') continue;
    found.putIfAbsent(c.id, () => r);
  }
  return found;
}
