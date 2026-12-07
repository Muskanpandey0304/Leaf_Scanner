import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image_picker/image_picker.dart';

import '../app_state.dart';
import '../dex.dart';
import '../strings.dart';
import '../theme.dart';
import 'dex_screen.dart';
import 'games_screen.dart';
import 'history_screen.dart';
import 'sample_screen.dart';
import 'scan_screen.dart';

class HomeScreen extends StatefulWidget {
  final AppState state;
  const HomeScreen({super.key, required this.state});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with RouteAware {
  final _picker = ImagePicker();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.state.language.addListener(_refresh); // the result screen can change the language
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) routeObserver.subscribe(this, route);
  }

  @override
  void didPopNext() => _refresh(); // back on this screen: the counts may have changed

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    widget.state.language.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _failed(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.state.t('went_wrong', {'e': '$e'}))));
  }

  Future<void> _scan(ImageSource source) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final picked = await _picker.pickImage(source: source, maxWidth: 1280, maxHeight: 1280, imageQuality: 92);
      if (picked == null || !mounted) return;
      final error = await Navigator.of(context).push<Object>(MaterialPageRoute(
        builder: (_) => ScanScreen(state: widget.state, photoPath: picked.path),
      ));
      if (error != null) _failed(error);
    } catch (e) {
      _failed(e);
    } finally {
      _busy = false;
      _refresh();
    }
  }

  void _about() {
    final crops = widget.state.kb.crops.map((c) => widget.state.kb.cropLabel(c)).toList();
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(widget.state.t('about_title')),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(widget.state.t('supported_plants'), style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(crops.join(', ')),
            const SizedBox(height: 12),
            Text(widget.state.t('about_body')),
            const SizedBox(height: 12),
            Text(widget.state.t('local_only')),
            const SizedBox(height: 12),
            Text(widget.state.t('mt_note'), style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 12),
            const Text(
                'Non-commercial portfolio project. Trained on PlantVillage (CC BY-SA 3.0), PlantDoc (CC BY 4.0) '
                'and PlantWild (CC BY-NC-ND 4.0).',
                style: TextStyle(fontSize: 12)),
            const SizedBox(height: 12),
            FutureBuilder<String>(
              future: rootBundle.loadString('assets/samples/CREDITS.txt'),
              builder: (_, snap) => Text(snap.data ?? '', style: const TextStyle(fontSize: 11)),
            ),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(widget.state.t('close')))],
      ),
    );
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    _refresh();
  }

  /// Clears everything one visitor did, so the next one starts clean.
  Future<void> _freshStart() async {
    final state = widget.state;
    var scoresToo = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text(state.t('fresh')),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(state.t('fresh_body')),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: scoresToo,
              title: Text(state.t('fresh_scores')),
              onChanged: (v) => setDialog(() => scoresToo = v ?? false),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(state.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(state.t('clear'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await state.history.clear();
    if (scoresToo) {
      for (final board in state.boards.values) {
        board.clear();
      }
    }
    if (!mounted) return;
    _refresh();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.t('cleared'))));
  }

  Widget _tile(IconData icon, String label, VoidCallback onTap, {String? count}) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Material(
        color: cs.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: cs.outlineVariant)),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: cs.primary, size: 28),
              const SizedBox(height: 6),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.2)),
              if (count != null) Text(count, style: TextStyle(color: cs.outline, fontSize: 12)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _tip(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconButton.outlined(
                tooltip: widget.state.t('theme_toggle'),
                style: IconButton.styleFrom(
                    foregroundColor: cs.primary,
                    backgroundColor: cs.surfaceContainerHigh,
                    side: BorderSide(color: cs.outlineVariant)),
                icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
                onPressed: toggleTheme,
              ),
              const Spacer(),
              IconButton(
                  tooltip: widget.state.t('fresh'), icon: const Icon(Icons.restart_alt_rounded), onPressed: _freshStart),
              PopupMenuButton<String>(
                tooltip: widget.state.t('language'),
                icon: const Icon(Icons.translate_rounded),
                initialValue: widget.state.lang,
                onSelected: (l) => widget.state.setLang(l),
                itemBuilder: (_) => [
                  for (final e in Strings.languages.entries) PopupMenuItem(value: e.key, child: Text(e.value)),
                ],
              ),
              IconButton(
                tooltip: widget.state.t('history'),
                icon: const Icon(Icons.history_rounded),
                onPressed: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => HistoryScreen(state: widget.state)));
                  _refresh();
                },
              ),
              IconButton(tooltip: widget.state.t('about'), icon: const Icon(Icons.info_outline_rounded), onPressed: _about),
            ]),
            const SizedBox(height: 4),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(.7, -.9),
                    radius: 1.2,
                    colors: [cs.primary.withValues(alpha: dark ? .22 : .08), cs.primary.withValues(alpha: 0)],
                  ),
                ),
                child: Column(children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: cs.surfaceContainerLow,
                        shape: BoxShape.circle,
                        border: Border.all(color: cs.outlineVariant)),
                    child: Icon(Icons.eco_outlined, size: 48, color: cs.primary),
                  ),
                  const SizedBox(height: 14),
                  Text('Leaf Scanner', textAlign: TextAlign.center, style: headingStyle(context, 'en', 46)),
                  const SizedBox(height: 6),
                  Text(widget.state.t('tagline'),
                      textAlign: TextAlign.center, style: tt.bodyLarge?.copyWith(color: cs.outline)),
                ]),
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 58,
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _scan(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_rounded),
                label: Text(widget.state.t('take_photo'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 54,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                    foregroundColor: cs.onSurface,
                    backgroundColor: cs.surfaceContainerLow,
                    side: BorderSide(color: cs.outlineVariant)),
                onPressed: _busy ? null : () => _scan(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_rounded),
                label: Text(widget.state.t('gallery'), style: const TextStyle(fontSize: 16)),
              ),
            ),
            const SizedBox(height: 14),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _tile(Icons.school_outlined, widget.state.t('games'), () => _open(GamesScreen(state: widget.state))),
                const SizedBox(width: 10),
                _tile(Icons.auto_stories_outlined, widget.state.t('dex'), () => _open(DexScreen(state: widget.state)),
                    count: '${foundInScans(widget.state.history.items, widget.state.kb).length}/${widget.state.kb.supported.length}'),
              ]),
            ),
            const SizedBox(height: 4),
            // a small way in, for showing a scan when there is no leaf at hand
            Center(
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: cs.outline, visualDensity: VisualDensity.compact),
                onPressed: _busy ? null : () => _open(SampleScreen(state: widget.state)),
                icon: const Icon(Icons.eco_outlined, size: 16),
                label: Text(widget.state.t('sample'), style: const TextStyle(fontSize: 13)),
              ),
            ),
            const SizedBox(height: 8),
            AppCard(
              margin: EdgeInsets.zero,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.state.t('tips_title'), style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                _tip(Icons.crop_free_rounded, widget.state.t('tip1')),
                _tip(Icons.wb_sunny_outlined, widget.state.t('tip2')),
                _tip(Icons.block_rounded, widget.state.t('tip3')),
              ]),
            ),
            const SizedBox(height: 18),
            Text(widget.state.t('scans_saved', {'n': '${widget.state.history.items.length}'}),
                textAlign: TextAlign.center, style: TextStyle(color: cs.outline)),
          ]),
        ),
      ),
    );
  }
}
