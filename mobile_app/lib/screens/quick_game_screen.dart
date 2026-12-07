import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../app_state.dart';
import '../game.dart';
import '../samples.dart';
import '../theme.dart';
import 'game_common.dart';

enum _Stage { intro, play, end }

/// "Healthy or Sick?": as many leaves as possible in 30 seconds. A wrong answer costs a point,
/// so tapping at random gets nowhere.
class QuickGameScreen extends StatefulWidget {
  final AppState state;
  final Random? random; // fixed in tests
  const QuickGameScreen({super.key, required this.state, this.random});

  static const length = Duration(seconds: 30);

  @override
  State<QuickGameScreen> createState() => _QuickGameScreenState();
}

class _QuickGameScreenState extends State<QuickGameScreen> with SingleTickerProviderStateMixin {
  late final Random _random = widget.random ?? Random();
  late final AnimationController _clock = AnimationController(vsync: this, duration: QuickGameScreen.length)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() => _stage = _Stage.end);
    });
  List<Sample> _samples = const [];
  QuickDeal? _deal;
  Sample? _leaf, _following;
  _Stage _stage = _Stage.intro;
  int _right = 0, _wrong = 0;
  bool? _flash; // was the last answer right? shown for a moment

  AppState get state => widget.state;
  String _t(String k, [Map<String, String> a = const {}]) => state.t(k, a);
  int get _points => max(0, _right - _wrong);

  @override
  void initState() {
    super.initState();
    loadSamples().then((s) {
      if (mounted) setState(() => _samples = s);
    });
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _start() {
    _deal = QuickDeal(_samples, state.kb, _random, state.seen);
    setState(() {
      _stage = _Stage.play;
      _right = _wrong = 0;
      _flash = null;
      _leaf = _deal!.next();
      _following = _deal!.next();
    });
    precacheImage(AssetImage(_following!.asset), context);
    _clock.forward(from: 0);
  }

  Future<void> _answer(bool healthy) async {
    if (_stage != _Stage.play || _flash != null) return;
    final right = healthy == (state.kb.of(_leaf!.id).kind == 'healthy');
    HapticFeedback.selectionClick();
    setState(() {
      _flash = right;
      right ? _right++ : _wrong++;
    });
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted || _stage != _Stage.play) return;
    setState(() {
      _flash = null;
      _leaf = _following;
      _following = _deal!.next();
    });
    precacheImage(AssetImage(_following!.asset), context);
  }

  Widget _button(String text, IconData icon, Color color, bool healthy) => Expanded(
        child: SizedBox(
          height: 96,
          child: Material(
            color: color.withValues(alpha: .14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: color, width: 2)),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => _answer(healthy),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, color: color, size: 30),
                const SizedBox(height: 4),
                Text(text, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
              ]),
            ),
          ),
        ),
      );

  /// The playing screen does not scroll: the buttons must stay under the thumbs.
  Widget _play() {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(_t('quick_game'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(children: [
            AnimatedBuilder(
              animation: _clock,
              builder: (_, __) => Column(children: [
                Row(children: [
                  Icon(Icons.timer_outlined, color: cs.outline, size: 20),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text(
                          _t('secs', {'s': (QuickGameScreen.length.inSeconds * (1 - _clock.value)).ceil().toString()}),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                  Text(_t('points', {'n': '$_points'}),
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: cs.primary)),
                ]),
                const SizedBox(height: 8),
                ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: 1 - _clock.value, minHeight: 7)),
              ]),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(fit: StackFit.expand, children: [
                    ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Image.asset(_leaf!.asset, fit: BoxFit.cover, gaplessPlayback: true)),
                    if (_flash != null)
                      Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: cs.surface, shape: BoxShape.circle),
                          child: Icon(_flash! ? Icons.check_circle_rounded : Icons.cancel_rounded,
                              size: 96,
                              color: _flash! ? StatusColors.healthy(context) : StatusColors.disease(context)),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              _button(_t('healthy_btn'), Icons.eco_rounded, StatusColors.healthy(context), true),
              const SizedBox(width: 12),
              _button(_t('sick_btn'), Icons.coronavirus_outlined, StatusColors.disease(context), false),
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_stage == _Stage.play) return _play();
    return GamePage(
      title: _stage == _Stage.intro ? '' : _t('quick_game'),
      pageKey: _stage.name,
      children: [
        if (_stage == _Stage.intro)
          GameIntro(
            state: state,
            game: GameId.quick,
            icon: Icons.bolt_rounded,
            title: _t('quick_game'),
            text: _t('quick_intro'),
            onStart: _samples.isEmpty ? null : _start,
          )
        else
          GameEnd(
            state: state,
            game: GameId.quick,
            icon: Icons.emoji_events_rounded,
            headline: _t('time_up'),
            result: _t('points', {'n': '$_points'}),
            detail: '${_t('right_n', {'n': '$_right'})}  ·  ${_t('mistakes', {'n': '$_wrong'})}',
            score: (name) => Score(name, _points, 0, 0, wrong: _wrong),
            onAgain: _start,
          ),
      ],
    );
  }
}
