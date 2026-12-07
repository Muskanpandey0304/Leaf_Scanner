import 'package:flutter/material.dart';

import '../app_state.dart';
import '../samples.dart';
import 'scan_screen.dart';

/// Built-in leaf photos, for trying the app without a leaf at hand.
class SampleScreen extends StatefulWidget {
  final AppState state;
  const SampleScreen({super.key, required this.state});

  @override
  State<SampleScreen> createState() => _SampleScreenState();
}

class _SampleScreenState extends State<SampleScreen> {
  final Future<List<Sample>> _samples = loadSamples();
  bool _busy = false;

  void _failed(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.state.t('went_wrong', {'e': '$e'}))));
  }

  Future<void> _scan(Sample s) async {
    if (_busy) return;
    _busy = true;
    try {
      final path = await sampleFile(s);
      if (!mounted) return;
      final error = await Navigator.of(context).push<Object>(MaterialPageRoute(
        builder: (_) => ScanScreen(state: widget.state, photoPath: path),
      ));
      if (error != null) _failed(error);
    } catch (e) {
      _failed(e);
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.state.t('sample_title'))),
      body: SafeArea(
        child: FutureBuilder<List<Sample>>(
          future: _samples,
          builder: (_, snap) {
            final shown = <String>{}; // one photo of each condition is enough here
            final samples = (snap.data ?? const <Sample>[]).where((s) => shown.add(s.id)).toList();
            return CustomScrollView(slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                sliver: SliverToBoxAdapter(
                    child: Text(widget.state.t('sample_note'), style: TextStyle(color: cs.outline))),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: .8),
                  itemCount: samples.length,
                  itemBuilder: (_, i) {
                    final s = samples[i];
                    // only the plant is named, so the game is not given away
                    final plant = widget.state.kb.of(s.id).cropName;
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _scan(s),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(
                          child: ClipRRect(
                              borderRadius: BorderRadius.circular(16), child: Image.asset(s.asset, fit: BoxFit.cover)),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(plant,
                              maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
                        ),
                      ]),
                    );
                  },
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}
