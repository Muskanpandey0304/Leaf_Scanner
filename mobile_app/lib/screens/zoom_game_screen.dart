import 'dart:math';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../game.dart';
import '../samples.dart';
import 'game_common.dart';

enum _Stage { intro, play, end }

/// "Zoom Mystery": the leaf starts very close and slowly zooms out. Answer early for more points.
class ZoomGameScreen extends StatefulWidget {
  final AppState state;
  final Random? random; // fixed in tests
  const ZoomGameScreen({super.key, required this.state, this.random});

  static const length = Duration(seconds: 10);
  static const closest = 4.0; // times magnified at the start

  @override
  State<ZoomGameScreen> createState() => _ZoomGameScreenState();
}

class _ZoomGameScreenState extends State<ZoomGameScreen> with SingleTickerProviderStateMixin {
  late final Random _random = widget.random ?? Random();
  late final AnimationController _out = AnimationController(vsync: this, duration: ZoomGameScreen.length);
  final _watch = Stopwatch();
  List<Sample> _samples = const [];
  List<Round> _rounds = const [];
  _Stage _stage = _Stage.intro;
  int _i = 0, _points = 0, _gained = 0;
  double _seconds = 0;
  String? _picked;

  AppState get state => widget.state;
  String _t(String k, [Map<String, String> a = const {}]) => state.t(k, a);

  @override
  void initState() {
    super.initState();
    loadSamples().then((s) {
      if (mounted) setState(() => _samples = s);
    });
  }

  @override
  void dispose() {
    _out.dispose();
    super.dispose();
  }

  void _start() {
    _rounds = makeGame(_samples, state.kb, _random, deck: state.zoomDeck);
    _i = _points = 0;
    _seconds = 0;
    _show();
  }

  void _show() {
    setState(() {
      _stage = _Stage.play;
      _picked = null;
    });
    _watch
      ..reset()
      ..start();
    _out.forward(from: 0);
  }

  void _pick(String id) {
    if (_picked != null) return;
    _watch.stop();
    _seconds += _watch.elapsedMilliseconds / 1000;
    setState(() {
      _picked = id;
      _gained = id == _rounds[_i].sample.id ? zoomPoints(_out.value) : 0;
      _points += _gained;
    });
    _out.animateTo(1, duration: const Duration(milliseconds: 600), curve: Curves.easeOut); // show the whole leaf
  }

  void _next() {
    if (_i + 1 < _rounds.length) {
      _i++;
      _show();
    } else {
      setState(() => _stage = _Stage.end);
    }
  }

  /// Magnifying about this point keeps the chosen spot of the photo in view all the way out.
  Alignment _anchor(Sample s) {
    double at(double centre) =>
        ((centre - .5 / ZoomGameScreen.closest) / (1 - 1 / ZoomGameScreen.closest)).clamp(0.0, 1.0) * 2 - 1;
    return Alignment(at(s.focusX), at(s.focusY));
  }

  List<Widget> _play() {
    final cs = Theme.of(context).colorScheme;
    final round = _rounds[_i];
    final truth = round.sample.id;
    return [
      Row(children: [
        Expanded(
            child: Text(_t('round_n', {'i': '${_i + 1}', 'n': '${_rounds.length}'}),
                style: TextStyle(color: cs.outline, fontWeight: FontWeight.w600))),
        Text(_t('points', {'n': '$_points'}),
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: cs.primary)),
      ]),
      const SizedBox(height: 10),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: AnimatedBuilder(
                animation: _out,
                builder: (_, photo) => Transform.scale(
                  scale: pow(ZoomGameScreen.closest, 1 - _out.value).toDouble(),
                  alignment: _anchor(round.sample),
                  child: photo,
                ),
                child: Image.asset(round.sample.asset, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      AnimatedBuilder(
        animation: _out,
        builder: (_, __) => Text(
            _picked == null
                ? _t('worth', {'n': '${zoomPoints(_out.value)}'})
                : _t('gained', {'n': '$_gained'}),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium),
      ),
      const SizedBox(height: 12),
      for (final id in round.choices)
        ChoiceButton(
          text: state.kb.of(id).title,
          right: id == truth,
          picked: id == _picked,
          revealed: _picked != null,
          onTap: _picked == null ? () => _pick(id) : null,
        ),
      if (_picked != null) NextButton(_i + 1 < _rounds.length ? _t('next') : _t('see_score'), _next),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return GamePage(
      title: _stage == _Stage.intro ? '' : _t('zoom_game'),
      pageKey: '${_stage.name}-$_i',
      children: switch (_stage) {
        _Stage.intro => [
            GameIntro(
              state: state,
              game: GameId.zoom,
              icon: Icons.zoom_in_rounded,
              title: _t('zoom_game'),
              text: _t('zoom_intro'),
              onStart: _samples.isEmpty ? null : _start,
            )
          ],
        _Stage.end => [
            GameEnd(
              state: state,
              game: GameId.zoom,
              icon: Icons.emoji_events_rounded,
              headline: _t('well_played'),
              result: _t('points', {'n': '$_points'}),
              detail: _t('secs', {'s': _seconds.round().toString()}),
              score: (name) => Score(name, _points, 0, _seconds),
              onAgain: _start,
            )
          ],
        _Stage.play => _play(),
      },
    );
  }
}
