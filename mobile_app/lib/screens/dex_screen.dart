import 'dart:io';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../dex.dart';
import '../models.dart';
import '../theme.dart';
import '../titles.dart';
import 'result_screen.dart';

/// The Leaf-dex: every condition the app knows, lit up once a scan has shown it.
class DexScreen extends StatefulWidget {
  final AppState state;
  const DexScreen({super.key, required this.state});

  @override
  State<DexScreen> createState() => _DexScreenState();
}

class _DexScreenState extends State<DexScreen> {
  /// Plants people around here are likely to have, shown before the rest.
  static const _first = ['Mango', 'Rose', 'Hibiscus', 'Money plant', 'Citrus'];

  Future<void> _open(ScanRecord r) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResultScreen(state: widget.state, record: r)));
    if (mounted) setState(() {});
  }

  Widget _tile(Info info, ScanRecord? record, double width) {
    final cs = Theme.of(context).colorScheme;
    final name = headingName(info.title, [info.cropName, info.crop]);
    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: record == null ? null : () => _open(record),
        child: Column(children: [
          Container(
            width: width,
            height: width,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: record == null ? cs.outlineVariant : cs.primary, width: record == null ? 1 : 2),
            ),
            child: record == null
                ? Icon(Icons.lock_outline_rounded, color: cs.outline.withValues(alpha: .5))
                : Image.file(File(record.imagePath),
                    fit: BoxFit.cover,
                    cacheWidth: 300,
                    errorBuilder: (_, __, ___) => Icon(Icons.eco_rounded, color: cs.primary)),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 50,
            child: Text(name,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 11.5,
                    height: 1.25,
                    color: record == null ? cs.outline : cs.onSurface,
                    fontWeight: record == null ? FontWeight.w400 : FontWeight.w700)),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final cs = Theme.of(context).colorScheme;
    final kb = state.kb;
    final found = foundInScans(state.history.items, kb);
    final total = kb.supported.length;
    final byPlant = <String, List<Info>>{};
    for (final i in kb.supported) {
      byPlant.putIfAbsent(i.crop, () => []).add(i);
    }
    int got(String plant) => byPlant[plant]!.where((i) => found.containsKey(i.id)).length;
    int rank(String plant) {
      final i = _first.indexOf(plant);
      return (got(plant) > 0 ? 0 : 100) + (i < 0 ? 50 : i);
    }

    final plants = byPlant.keys.toList()
      ..sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : a.compareTo(b));

    return Scaffold(
      appBar: AppBar(title: Text(state.t('dex'))),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final width = (box.maxWidth - 32 - 20) / 3;
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            itemCount: plants.length + 1,
            itemBuilder: (_, n) {
              if (n == 0) {
                return AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(state.t('dex_found', {'n': '${found.length}', 'm': '$total'}),
                        textAlign: TextAlign.center, style: headingStyle(context, state.lang, 32)),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                          value: total == 0 ? 0 : found.length / total,
                          minHeight: 9,
                          backgroundColor: cs.outlineVariant),
                    ),
                    const SizedBox(height: 10),
                    Text(state.t('dex_hint'),
                        textAlign: TextAlign.center, style: TextStyle(color: cs.outline, fontSize: 12.5)),
                  ]),
                );
              }
              final plant = plants[n - 1];
              // collected first, so a new find is easy to see
              final items = [...byPlant[plant]!]
                ..sort((a, b) => (found.containsKey(a.id) ? 0 : 1) - (found.containsKey(b.id) ? 0 : 1));
              return Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('${kb.cropLabel(plant)}   ${got(plant)}/${items.length}',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700, color: got(plant) > 0 ? cs.primary : null)),
                  ),
                  Wrap(spacing: 10, runSpacing: 6, children: [for (final i in items) _tile(i, found[i.id], width)]),
                ]),
              );
            },
          );
        }),
      ),
    );
  }
}
