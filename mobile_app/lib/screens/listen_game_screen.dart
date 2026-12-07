import 'dart:math';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../game.dart';
import '../lang_switch.dart';
import '../samples.dart';
import '../speaker.dart';
import '../speech_text.dart';
import '../strings.dart';
import '../theme.dart';
import 'game_common.dart';

enum _Stage { intro, play, end }

/// "Listen and Find": the signs of a problem are read out, the player taps the leaf that has them.
class ListenGameScreen extends StatefulWidget {
  final AppState state;
  final Random? random; // fixed in tests
  const ListenGameScreen({super.key, required this.state, this.random});

  @override
  State<ListenGameScreen> createState() => _ListenGameScreenState();
}

class _ListenGameScreenState extends State<ListenGameScreen> {
  late final Random _random = widget.random ?? Random();
  final _watch = Stopwatch();
  List<Sample> _samples = const [];
  List<ListenRound> _rounds = const [];
  _Stage _stage = _Stage.intro;
  int _i = 0, _you = 0;
  double _seconds = 0;
  Sample? _picked;
  bool _warned = false; // about a missing voice

  AppState get state => widget.state;
  String _t(String k, [Map<String, String> a = const {}]) => state.t(k, a);

  @override
  void initState() {
    super.initState();
    state.speaker.prepare(state.lang, voice: state.voiceFor(state.lang)); // ready for the first question
    loadSamples().then((s) {
      if (mounted) setState(() => _samples = s);
    });
  }

  @override
  void dispose() {
    state.speaker.stop();
    super.dispose();
  }

  void _start() {
    _rounds = makeListenGame(_samples, state.kb, _random, deck: state.listenDeck);
    _i = _you = 0;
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
    _read();
  }

  Future<void> _read() async {
    final lang = state.lang;
    final signs = state.kb.of(_rounds[_i].answer.id).signs;
    final result = await state.speaker.speak(joinSpeech(signs, lang), lang, voice: state.voiceFor(lang));
    if (!mounted || result == SpeakResult.ok || _warned) return;
    _warned = true;
    final key = switch (result) {
      SpeakResult.slowVoice => 'voice_slow',
      SpeakResult.noVoice => 'no_voice',
      _ => 'speak_error',
    };
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(_t(key, {'l': Strings.languages[lang] ?? lang}))));
  }

  void _pick(Sample s) {
    if (_picked != null) return;
    _watch.stop();
    _seconds += _watch.elapsedMilliseconds / 1000;
    state.speaker.stop();
    setState(() {
      _picked = s;
      if (s.file == _rounds[_i].answer.file) _you++;
    });
  }

  void _next() {
    state.speaker.stop();
    if (_i + 1 < _rounds.length) {
      _i++;
      _show();
    } else {
      setState(() => _stage = _Stage.end);
    }
  }

  Future<void> _setLang(String lang) async {
    if (lang == state.lang) return;
    final saved = state.setLang(lang); // takes effect at once, then is saved
    setState(() {});
    if (_stage == _Stage.play && _picked == null) {
      _read();
    } else {
      state.speaker.prepare(lang, voice: state.voiceFor(lang));
    }
    await saved;
  }

  Widget _photo(Sample s) {
    final cs = Theme.of(context).colorScheme;
    final shown = _picked != null;
    final right = s.file == _rounds[_i].answer.file;
    final mine = s.file == _picked?.file;
    final mark = shown && right
        ? (StatusColors.healthy(context), Icons.check_circle_rounded)
        : shown && mine
            ? (StatusColors.disease(context), Icons.cancel_rounded)
            : null;
    return GestureDetector(
      key: ValueKey(s.file),
      onTap: () => _pick(s),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: mark?.$1 ?? cs.outlineVariant, width: mark == null ? 1.6 : 4)),
        child: Stack(fit: StackFit.expand, children: [
          LeafPhoto(s.asset),
          if (mark != null)
            Positioned(
              right: 6,
              top: 6,
              child: DecoratedBox(
                  decoration: BoxDecoration(color: cs.surface, shape: BoxShape.circle),
                  child: Icon(mark.$2, color: mark.$1, size: 30)),
            ),
        ]),
      ),
    );
  }

  List<Widget> _play() {
    final cs = Theme.of(context).colorScheme;
    final round = _rounds[_i];
    final info = state.kb.of(round.answer.id);
    final right = _picked?.file == round.answer.file;
    return [
      Row(children: [
        Expanded(
            child: Text(_t('q_n', {'i': '${_i + 1}', 'n': '${_rounds.length}'}),
                style: TextStyle(color: cs.outline, fontWeight: FontWeight.w600))),
        Text('$_you', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: cs.primary)),
        const SizedBox(width: 4),
        Icon(Icons.check_circle_outline_rounded, color: cs.primary, size: 20),
      ]),
      const SizedBox(height: 10),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OutlinedButton.icon(
              onPressed: _read, icon: const Icon(Icons.volume_up_rounded), label: Text(_t('listen_again'))),
          const SizedBox(height: 8),
          for (final sign in info.signs)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('•  ', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800)),
                Expanded(child: Text(sign)),
              ]),
            ),
        ]),
      ),
      Text(
          _picked == null
              ? _t('which_leaf')
              : right
                  ? '${_t('right')} ${info.title}'
                  : _t('correct_answer', {'t': info.title}),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 10),
      GridView.count(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (final s in round.choices) _photo(s)],
      ),
      if (_picked != null) ...[
        const SizedBox(height: 14),
        NextButton(_i + 1 < _rounds.length ? _t('next_q') : _t('see_score'), _next),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    return GamePage(
      title: _stage == _Stage.intro ? '' : _t('listen_game'),
      pageKey: '${_stage.name}-$_i',
      actions: [
        if (_stage != _Stage.end) ...[LangSwitch(current: state.lang, onPick: _setLang), const SizedBox(width: 12)]
      ],
      children: switch (_stage) {
        _Stage.intro => [
            GameIntro(
              state: state,
              game: GameId.listen,
              icon: Icons.hearing_rounded,
              title: _t('listen_game'),
              text: _t('listen_intro'),
              onStart: _samples.isEmpty ? null : _start,
            )
          ],
        _Stage.end => [
            GameEnd(
              state: state,
              game: GameId.listen,
              icon: Icons.emoji_events_rounded,
              headline: _t('well_played'),
              result: '$_you/${_rounds.length}',
              detail: _t('secs', {'s': _seconds.round().toString()}),
              score: (name) => Score(name, _you, 0, _seconds),
              onAgain: _start,
            )
          ],
        _Stage.play => _play(),
      },
    );
  }
}
