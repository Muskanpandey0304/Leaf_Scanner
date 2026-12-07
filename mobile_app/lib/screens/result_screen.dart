import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../lang_switch.dart';
import '../models.dart';
import '../speaker.dart';
import '../speech_text.dart';
import '../strings.dart';
import '../theme.dart';
import '../titles.dart';

enum _Mode { unknown, healthy, disease, unnamed }

class ResultScreen extends StatefulWidget {
  final AppState state;
  final ScanRecord record;
  const ResultScreen({super.key, required this.state, required this.record});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  Knowledge get kb => widget.state.kb;
  ScanRecord get rec => widget.record;

  String _speech = ''; // the whole result, as text for the voice
  String _sample = ''; // headline only, played when a voice is chosen

  @override
  void initState() {
    super.initState();
    _prepareVoice();
  }

  /// So that Listen starts at once when it is tapped.
  void _prepareVoice() {
    final lang = widget.state.lang;
    widget.state.speaker.prepare(lang, voice: widget.state.voiceFor(lang));
  }

  @override
  void dispose() {
    widget.state.speaker.stop();
    super.dispose();
  }

  void _say(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 9)));
  }

  Future<void> _speak(String text, {String? voice}) async {
    final lang = widget.state.lang;
    final r = await widget.state.speaker.speak(text, lang, voice: voice ?? widget.state.voiceFor(lang));
    if (r == SpeakResult.slowVoice) {
      _say(_t('voice_slow', {'l': Strings.languages[lang] ?? lang}));
    } else if (r == SpeakResult.noVoice) {
      _say(_t('no_voice', {'l': Strings.languages[lang] ?? lang}));
    } else if (r == SpeakResult.error) {
      _say(_t('speak_error'));
    }
  }

  Future<void> _listenOrStop() async {
    final sp = widget.state.speaker;
    if (sp.speaking.value) {
      await sp.stop();
    } else {
      await _speak(_speech);
    }
  }

  Future<void> _pickVoice() async {
    final lang = widget.state.lang;
    final voices = await widget.state.speaker.voices(lang);
    if (!mounted) return;
    if (voices.isEmpty) {
      _say(_t('voice_slow', {'l': Strings.languages[lang] ?? lang}));
      return;
    }
    final current = widget.state.voiceFor(lang);
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Text(_t('voice'), style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          ListTile(
            title: Text(_t('voice_default')),
            trailing: current == null ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(ctx, ''),
          ),
          for (var i = 0; i < voices.length; i++)
            ListTile(
              title: Text(_t('voice_n', {'n': '${i + 1}'})),
              trailing: current == voices[i].name ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(ctx, voices[i].name),
            ),
          if (widget.state.speaker.voiceInUse.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(_t('voice_using', {'n': widget.state.speaker.voiceInUse}),
                  style: TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.outline)),
            ),
        ]),
      ),
    );
    if (picked == null) return;
    final name = picked.isEmpty ? null : picked;
    await widget.state.setVoice(lang, name);
    await _speak(_sample, voice: name); // play the headline so the new voice is heard straight away
  }

  Future<void> _setLang(String l) async {
    if (l == widget.state.lang) return;
    final stopped = widget.state.speaker.stop();
    final saved = widget.state.setLang(l); // switches at once, then saves the choice
    setState(() {});
    await stopped;
    if (mounted) _prepareVoice();
    await saved;
  }

  Future<void> _toggleStep(int i) async {
    setState(() => rec.done.contains(i) ? rec.done.remove(i) : rec.done.add(i));
    await widget.state.history.update(rec);
  }

  Future<void> _setFeedback(String v) async {
    setState(() {
      rec.feedback = v;
      if (v == 'yes') rec.trueLabel = null;
    });
    await widget.state.history.update(rec);
  }

  Future<void> _saveTrueLabel(String? v) async {
    setState(() => rec.trueLabel = v);
    await widget.state.history.update(rec);
  }

  String _bandLabel(String band) => widget.state.ui.band(band);
  String _t(String k, [Map<String, String> a = const {}]) => widget.state.t(k, a);

  Widget _cardTitle(IconData icon, String title, {Color? accent, Widget? trailing}) => Row(children: [
        Icon(icon, size: 20, color: accent ?? Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
        if (trailing != null) trailing,
      ]);

  Widget _card({required IconData icon, required String title, required Widget child, Color? accent}) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _cardTitle(icon, title, accent: accent),
          const SizedBox(height: 10),
          child,
        ]),
      );

  /// The advice as steps that can be ticked off, with a ring that fills up.
  Widget _checklist(List<String> steps) {
    final cs = Theme.of(context).colorScheme;
    final done = rec.done.where((i) => i < steps.length).length;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _cardTitle(
          Icons.healing_outlined,
          _t('what_to_do'),
          trailing: SizedBox(
            width: 38,
            height: 38,
            child: Stack(alignment: Alignment.center, children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: done / steps.length),
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => SizedBox.expand(
                    child: CircularProgressIndicator(value: v, strokeWidth: 3.5, backgroundColor: cs.outlineVariant)),
              ),
              Text('$done/${steps.length}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < steps.length; i++) _step(i, steps[i]),
        if (done == steps.length) _AllDone(_t('all_done')),
      ]),
    );
  }

  Widget _step(int i, String text) {
    final cs = Theme.of(context).colorScheme;
    final ticked = rec.done.contains(i);
    return Semantics(
      checked: ticked,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _toggleStep(i),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: ticked ? cs.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: ticked ? cs.primary : cs.outline, width: 1.6),
              ),
              child: ticked ? Icon(Icons.check_rounded, size: 16, color: cs.onPrimary) : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: TextStyle(
                      height: 1.35,
                      color: ticked ? cs.outline : null,
                      decoration: ticked ? TextDecoration.lineThrough : null)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _bullets(List<String> items) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: items
            .map((s) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(padding: EdgeInsets.only(top: 7, right: 10), child: Icon(Icons.circle, size: 6)),
                    Expanded(child: Text(s, style: const TextStyle(height: 1.35))),
                  ]),
                ))
            .toList(),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = rec.top.first;
    final info = kb.of(c.id);
    final mode = info.kind == 'unknown'
        ? _Mode.unknown
        : (info.kind == 'healthy' ? _Mode.healthy : (info.kind == 'unnamed_disease' ? _Mode.unnamed : _Mode.disease));
    final sure = c.confidence >= kSureConfidence;
    final plant = [info.cropName, info.crop];

    late final Color base;
    late final IconData icon;
    late final String headline;
    late final String sub;
    switch (mode) {
      case _Mode.unknown:
        base = StatusColors.unknown(context);
        icon = Icons.help_outline_rounded;
        headline = _t('not_sure_head');
        sub = _t('not_sure_sub');
        break;
      case _Mode.healthy:
        base = StatusColors.healthy(context);
        icon = Icons.check_circle_rounded;
        headline = _t('healthy_head');
        sub = info.crop.isEmpty
            ? _t('healthy_sub')
            : '${_t('healthy_sub')} ${_t('plant_n', {'p': info.cropName})}';
        break;
      case _Mode.unnamed:
        base = StatusColors.disease(context);
        icon = Icons.report_problem_outlined;
        headline = info.title;
        sub = info.summary;
        break;
      case _Mode.disease:
        base = sure ? StatusColors.disease(context) : StatusColors.unsure(context);
        icon = Icons.warning_amber_rounded;
        final name = headingName(info.title, plant);
        headline = sure ? name : _t(c.band == 'medium' ? 'likely' : 'uncertain', {'t': name});
        sub = info.crop.isEmpty ? '' : _t('plant_n', {'p': info.cropName});
        break;
    }
    // the voice names the plant once: skip the "Plant:" line when the name already has it
    final spokenSub = mode == _Mode.disease && namesPlant(headline, plant) ? '' : sub;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bannerBg = base.withValues(alpha: dark ? .12 : .10);
    final lookalikes = info.lookalikes.map((id) => kb.of(id).title).toList();
    final choices = kb.supported.toList()..sort((a, b) => a.title.compareTo(b.title));

    final lang = widget.state.lang;
    final parts = <String>[headline, spokenSub];
    if (mode == _Mode.disease) {
      if (info.cause.isNotEmpty) parts.add(info.cause);
      if (info.actions.isNotEmpty) parts..add(_t('what_to_do'))..addAll(info.actions);
      if (info.prevention.isNotEmpty) parts..add(_t('prevention'))..addAll(info.prevention);
      parts.add(_t('guidance'));
    } else if (mode == _Mode.unnamed) {
      parts..add(_t('what_to_do'))..addAll(info.actions);
    } else if (mode == _Mode.healthy) {
      parts..add(_t('keep_healthy'))..addAll(info.actions);
    } else {
      parts..add(_t('better_scan'))..addAll(info.actions);
    }
    _speech = joinSpeech(parts, lang);
    _sample = joinSpeech([headline, spokenSub], lang);

    return Scaffold(
      appBar: AppBar(
        title: Text(_t('result')),
        actions: [LangSwitch(current: lang, onPick: _setLang), const SizedBox(width: 12)],
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Image.file(File(rec.imagePath), height: 250, width: double.infinity, fit: BoxFit.cover),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: bannerBg, borderRadius: BorderRadius.circular(22), border: Border.all(color: base.withValues(alpha: .6))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, color: base, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(headline, style: headingStyle(context, lang, 30)),
                ),
              ]),
              if (sub.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(sub, style: Theme.of(context).textTheme.bodyMedium),
              ],
              if (mode != _Mode.unknown) ...[
                const SizedBox(height: 14),
                Row(children: [
                  Text(_t('conf', {'b': _bandLabel(c.band), 'p': '${(c.confidence * 100).round()}'}),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ]),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: c.confidence, minHeight: 9, color: base, backgroundColor: base.withAlpha(40)),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<bool>(
            valueListenable: widget.state.speaker.speaking,
            builder: (_, on, __) => Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _listenOrStop,
                  icon: Icon(on ? Icons.stop_rounded : Icons.volume_up_rounded),
                  label: Text(on ? _t('stop_listen') : _t('listen')),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: _pickVoice,
                tooltip: _t('voice'),
                icon: const Icon(Icons.record_voice_over_outlined),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          if (mode == _Mode.disease) ...[
            if (info.cause.isNotEmpty) _card(icon: Icons.biotech_outlined, title: _t('cause'), child: Text(info.cause, style: const TextStyle(height: 1.35))),
            if (info.actions.isNotEmpty) _checklist(info.actions),
            if (info.prevention.isNotEmpty) _card(icon: Icons.shield_outlined, title: _t('prevention'), child: _bullets(info.prevention)),
            if (info.signs.isNotEmpty) _card(icon: Icons.visibility_outlined, title: _t('looks_like'), child: _bullets(info.signs)),
            if (lookalikes.isNotEmpty)
              _card(icon: Icons.compare_arrows_rounded, title: _t('confused'), child: Text(lookalikes.join(', '))),
            Padding(
              padding: const EdgeInsets.only(bottom: 12, left: 4, right: 4),
              child: Text(_t('guidance'),
                  style: TextStyle(color: cs.outline, fontSize: 12)),
            ),
          ] else if (mode == _Mode.unnamed) ...[
            if (info.actions.isNotEmpty) _checklist(info.actions),
          ] else if (mode == _Mode.healthy) ...[
            _card(icon: Icons.spa_outlined, title: _t('keep_healthy'), child: _bullets(info.actions)),
          ] else ...[
            _card(icon: Icons.photo_camera_outlined, title: _t('better_scan'), child: _bullets(info.actions)),
          ],
          _card(
            icon: Icons.rate_review_outlined,
            title: _t('was_right'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _setFeedback('yes'),
                    icon: Icon(rec.feedback == 'yes' ? Icons.check_circle : Icons.thumb_up_alt_outlined),
                    label: Text(_t('yes')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _setFeedback('no'),
                    icon: Icon(rec.feedback == 'no' ? Icons.cancel : Icons.thumb_down_alt_outlined),
                    label: Text(_t('no')),
                  ),
                ),
              ]),
              if (rec.feedback == 'no') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: rec.trueLabel,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: _t('really_what'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
                  items: [
                    DropdownMenuItem(value: 'other', child: Text(_t('other'))),
                    for (final i in choices) DropdownMenuItem(value: i.id, child: Text(i.title, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: _saveTrueLabel,
                ),
              ],
              if (rec.feedback != null)
                Padding(padding: const EdgeInsets.only(top: 8), child: Text(_t('saved'), style: TextStyle(color: cs.outline))),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A small celebration when every step is ticked.
class _AllDone extends StatelessWidget {
  final String text;
  const _AllDone(this.text);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        builder: (_, v, __) => Row(children: [
          CustomPaint(
            painter: _BurstPainter(v, cs.primary),
            child: Transform.scale(
              scale: Curves.elasticOut.transform(v),
              child: Icon(Icons.eco_rounded, color: cs.primary, size: 28),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: TextStyle(fontWeight: FontWeight.w700, color: cs.primary))),
        ]),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  final double v;
  final Color color;
  _BurstPainter(this.v, this.color);

  @override
  bool shouldRepaint(_BurstPainter old) => old.v != v || old.color != color;

  @override
  void paint(Canvas canvas, Size size) {
    if (v >= 1) return;
    final centre = size.center(Offset.zero);
    final spread = 10 + 34 * Curves.easeOutCubic.transform(v);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      canvas.drawCircle(centre + Offset(math.cos(a), math.sin(a)) * spread * (i.isEven ? 1 : .7), i.isEven ? 2.6 : 1.8,
          Paint()..color = color.withValues(alpha: 1 - v));
    }
  }
}
