import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../game.dart';
import '../samples.dart';
import '../theme.dart';
import 'game_common.dart';

enum _Stage { intro, play, end }

/// "Memory Match": turn over two cards at a time to pair each leaf photo with its name.
class MemoryGameScreen extends StatefulWidget {
  final AppState state;
  final Random? random; // fixed in tests
  const MemoryGameScreen({super.key, required this.state, this.random});

  @override
  State<MemoryGameScreen> createState() => _MemoryGameScreenState();
}

class _MemoryGameScreenState extends State<MemoryGameScreen> {
  late final Random _random = widget.random ?? Random();
  final _watch = Stopwatch();
  Timer? _tick, _flipBack, _finish;
  List<Sample> _samples = const [];
  List<MemoryCard> _cards = const [];
  final _open = <int>[]; // turned up, not yet paired
  final _found = <int>{};
  _Stage _stage = _Stage.intro;
  int _misses = 0;
  double _seconds = 0;

  AppState get state => widget.state;
  String _t(String k, [Map<String, String> a = const {}]) => state.t(k, a);
  int get _tries => _found.length ~/ 2 + _misses;

  @override
  void initState() {
    super.initState();
    loadSamples().then((s) {
      if (mounted) setState(() => _samples = s);
    });
  }

  @override
  void dispose() {
    _stopTimers();
    super.dispose();
  }

  void _stopTimers() {
    _tick?.cancel();
    _flipBack?.cancel();
    _finish?.cancel();
  }

  void _start() {
    _stopTimers();
    setState(() {
      _cards = makeMemory(_samples, _random, deck: state.memoryDeck);
      _open.clear();
      _found.clear();
      _misses = 0;
      _stage = _Stage.play;
    });
    _watch
      ..reset()
      ..start();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  void _turn(int i) {
    if (_open.length >= 2 || _open.contains(i) || _found.contains(i)) return;
    setState(() => _open.add(i));
    if (_open.length < 2) return;
    if (_cards[_open[0]].pairsWith(_cards[_open[1]])) {
      setState(() {
        _found.addAll(_open);
        _open.clear();
      });
      if (_found.length == _cards.length) {
        _watch.stop();
        _seconds = _watch.elapsedMilliseconds / 1000;
        _tick?.cancel();
        // a moment to see the last pair
        _finish = Timer(const Duration(milliseconds: 900), () => setState(() => _stage = _Stage.end));
      }
    } else {
      _misses++;
      _flipBack = Timer(const Duration(milliseconds: 1100), () => setState(_open.clear));
    }
  }

  /// The name without the plain-words explanation some Hindi and Marathi titles carry.
  String _shortName(String id) => state.kb.of(id).title.split(', ').first;

  Widget _card(int i) {
    final cs = Theme.of(context).colorScheme;
    final card = _cards[i];
    final found = _found.contains(i);
    final up = found || _open.contains(i);
    final Widget face;
    if (!up) {
      face = Center(child: Icon(Icons.eco_outlined, size: 34, color: cs.primary.withValues(alpha: .7)));
    } else if (card.isPhoto) {
      face = Image.asset(card.sample.asset, fit: BoxFit.cover, width: double.infinity, height: double.infinity);
    } else {
      face = Center(
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 96,
              child: Text(_shortName(card.sample.id),
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      );
    }
    return GestureDetector(
      key: ValueKey('card$i'),
      onTap: () => _turn(i),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        transitionBuilder: (child, a) => AnimatedBuilder(
          animation: a,
          builder: (_, __) => Transform.scale(scaleX: a.value, child: child),
        ),
        child: Container(
          key: ValueKey(up),
          width: double.infinity,
          height: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
              color: up ? cs.surfaceContainerHigh : cs.primaryContainer,
              borderRadius: BorderRadius.circular(16)),
          foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: found ? StatusColors.healthy(context) : cs.outlineVariant, width: found ? 3 : 1.4)),
          child: face,
        ),
      ),
    );
  }

  List<Widget> _play() {
    final cs = Theme.of(context).colorScheme;
    return [
      Row(children: [
        Expanded(
            child: Text(_t('secs', {'s': (_watch.elapsedMilliseconds / 1000).floor().toString()}),
                style: TextStyle(color: cs.outline, fontWeight: FontWeight.w600))),
        Text(_t('tries', {'n': '$_tries'}),
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: cs.primary)),
      ]),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: .82,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (var i = 0; i < _cards.length; i++) _card(i)],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return GamePage(
      title: _stage == _Stage.intro ? '' : _t('memory_game'),
      pageKey: _stage.name,
      children: switch (_stage) {
        _Stage.intro => [
            GameIntro(
              state: state,
              game: GameId.memory,
              icon: Icons.grid_view_rounded,
              title: _t('memory_game'),
              text: _t('memory_intro'),
              onStart: _samples.isEmpty ? null : _start,
            )
          ],
        _Stage.end => [
            GameEnd(
              state: state,
              game: GameId.memory,
              icon: Icons.emoji_events_rounded,
              headline: _t('all_matched'),
              result: _t('tries', {'n': '$_tries'}),
              detail: _t('secs', {'s': _seconds.round().toString()}),
              score: (name) => Score(name, _cards.length ~/ 2, 0, _seconds, wrong: _misses),
              onAgain: _start,
            )
          ],
        _Stage.play => _play(),
      },
    );
  }
}
