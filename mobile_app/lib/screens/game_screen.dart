import 'dart:math';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../game.dart';
import '../samples.dart';
import '../theme.dart';
import 'game_common.dart';
import 'scan_screen.dart';

enum _Stage { intro, guess, thinking, reveal, end }

/// "Beat the AI": guess what is wrong with a leaf, then see what the model says.
/// The player picks from three answers; the model picks from everything it knows.
class GameScreen extends StatefulWidget {
  final AppState state;
  final Random? random; // fixed in tests
  const GameScreen({super.key, required this.state, this.random});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final Random _random = widget.random ?? Random();
  final _watch = Stopwatch();
  List<Sample> _samples = const [];
  List<Round> _rounds = const [];
  _Stage _stage = _Stage.intro;
  int _i = 0, _you = 0, _ai = 0;
  double _seconds = 0;
  String _picked = '', _aiPicked = '';
  Future<String> _aiAnswer = Future.value('');

  AppState get state => widget.state;
  String _t(String k, [Map<String, String> a = const {}]) => state.t(k, a);
  String _title(String id) {
    final info = state.kb.of(id);
    return id.isEmpty || info.kind == 'unknown' ? _t('not_sure_short') : info.title;
  }

  @override
  void initState() {
    super.initState();
    loadSamples().then((s) {
      if (mounted) setState(() => _samples = s);
    });
  }

  void _start() {
    setState(() {
      _rounds = makeGame(_samples, state.kb, _random, deck: state.aiDeck);
      _i = _you = _ai = 0;
      _seconds = 0;
    });
    _show();
  }

  void _show() {
    _aiAnswer = _askAi(_rounds[_i].sample).catchError((Object _) => '');
    _watch
      ..reset()
      ..start();
    setState(() => _stage = _Stage.guess);
  }

  Future<String> _askAi(Sample s) async => (await state.classifier.classify(await sampleFile(s))).first.id;

  Future<void> _pick(String id) async {
    if (_stage != _Stage.guess) return;
    _watch.stop();
    _seconds += _watch.elapsedMilliseconds / 1000;
    setState(() {
      _picked = id;
      _stage = _Stage.thinking;
    });
    final shown = Future<void>.delayed(const Duration(milliseconds: 1100));
    final answer = await _aiAnswer;
    await shown;
    if (!mounted) return;
    final truth = _rounds[_i].sample.id;
    setState(() {
      _aiPicked = answer;
      if (_picked == truth) _you++;
      if (answer == truth) _ai++;
      _stage = _Stage.reveal;
    });
  }

  void _next() {
    if (_i + 1 < _rounds.length) {
      _i++;
      _show();
    } else {
      setState(() => _stage = _Stage.end);
    }
  }

  List<Widget> _play() {
    final cs = Theme.of(context).colorScheme;
    final round = _rounds[_i];
    final truth = round.sample.id;
    final aiRight = _aiPicked == truth;
    return [
      Row(children: [
        Expanded(
            child: Text(_t('round_n', {'i': '${_i + 1}', 'n': '${_rounds.length}'}),
                style: TextStyle(color: cs.outline, fontWeight: FontWeight.w600))),
        Text('${_t('you')} $_you  ·  ${_t('ai')} $_ai',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: cs.primary)),
      ]),
      const SizedBox(height: 10),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: AspectRatio(
            aspectRatio: 1,
            child: Stack(fit: StackFit.expand, children: [
              Padding(padding: const EdgeInsets.all(10), child: LeafPhoto(round.sample.asset)),
              if (_stage == _Stage.thinking) const SweepOverlay(inset: 10),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text(_stage == _Stage.thinking ? _t('ai_thinking') : _t('what_is_it'),
          textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 12),
      for (final id in round.choices)
        ChoiceButton(
          text: _title(id),
          right: id == truth,
          picked: id == _picked && _stage != _Stage.guess,
          revealed: _stage == _Stage.reveal,
          waiting: _stage == _Stage.thinking,
          onTap: _stage == _Stage.guess ? () => _pick(id) : null,
        ),
      if (_stage == _Stage.reveal) ...[
        AppCard(
          child: Row(children: [
            Icon(aiRight ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: aiRight ? StatusColors.healthy(context) : StatusColors.disease(context)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_t('ai_said', {'t': _title(_aiPicked)}), style: const TextStyle(fontWeight: FontWeight.w700)),
                if (!aiRight) Text(_t('correct_answer', {'t': _title(truth)})),
              ]),
            ),
          ]),
        ),
        NextButton(_i + 1 < _rounds.length ? _t('next') : _t('see_score'), _next),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    return GamePage(
      title: _stage == _Stage.intro ? '' : _t('game'),
      pageKey: '${_stage == _Stage.end}-${_stage == _Stage.intro}-$_i',
      children: switch (_stage) {
        _Stage.intro => [
            GameIntro(
              state: state,
              game: GameId.ai,
              icon: Icons.sports_esports_outlined,
              title: _t('game'),
              text: _t('game_intro', {'n': '${state.kb.supported.length}'}),
              onStart: _samples.isEmpty ? null : _start,
            )
          ],
        _Stage.end => [
            GameEnd(
              state: state,
              game: GameId.ai,
              icon: _you >= _ai ? Icons.emoji_events_rounded : Icons.smart_toy_outlined,
              headline: _t(_you > _ai ? 'you_win' : (_you < _ai ? 'ai_wins' : 'tie')),
              result: '${_t('you')} $_you  ·  ${_t('ai')} $_ai',
              detail: _t('secs', {'s': _seconds.round().toString()}),
              score: (name) => Score(name, _you, _ai, _seconds),
              onAgain: _start,
            )
          ],
        _ => _play(),
      },
    );
  }
}
