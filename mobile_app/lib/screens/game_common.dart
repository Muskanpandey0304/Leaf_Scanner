// What the five games share: the page, the start screen, the end screen and the leaderboard.
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../game.dart';
import '../theme.dart';

/// The two things shown next to a name on a leaderboard.
(String, String) scoreLabels(AppState state, GameId game, Score s) {
  final time = state.t('secs', {'s': s.seconds.round().toString()});
  return switch (game) {
    GameId.ai || GameId.listen => ('${s.you}/5', time),
    GameId.quick => ('${s.you}', state.t('mistakes', {'n': '${s.wrong}'})),
    GameId.zoom => ('${s.you}', time),
    GameId.memory => (state.t('tries', {'n': '${s.you + s.wrong}'}), time),
  };
}

class GamePage extends StatelessWidget {
  final String title;
  final Object pageKey; // a new key starts the page at the top again
  final List<Widget> children;
  final List<Widget> actions;
  const GamePage(
      {super.key, required this.title, required this.pageKey, required this.children, this.actions = const []});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title), actions: actions),
        body: SafeArea(
          child: ListView(
            key: ValueKey(pageKey),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)],
          ),
        ),
      );
}

class BigButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  const BigButton(this.text, this.onPressed, {super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 54,
        child: FilledButton(
            onPressed: onPressed, child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
      );
}

/// The button to go on, which appears under the answers. The page scrolls so it can be seen.
class NextButton extends StatefulWidget {
  final String text;
  final VoidCallback onPressed;
  const NextButton(this.text, this.onPressed, {super.key});

  @override
  State<NextButton> createState() => _NextButtonState();
}

class _NextButtonState extends State<NextButton> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(context,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOut,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    });
  }

  @override
  Widget build(BuildContext context) => BigButton(widget.text, widget.onPressed);
}

class ScoreBoard extends StatelessWidget {
  final AppState state;
  final GameId game;
  final Score? mine; // highlighted
  const ScoreBoard({super.key, required this.state, required this.game, this.mine});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final top = state.boards[game]!.top;
    return AppCard(
      margin: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.emoji_events_outlined, color: cs.primary, size: 20),
          const SizedBox(width: 8),
          Text(state.t('leaderboard'),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        if (top.isEmpty) Text(state.t('no_players'), style: TextStyle(color: cs.outline)),
        for (var i = 0; i < top.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
                color: identical(top[i], mine) ? cs.primary.withValues(alpha: .16) : null,
                borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              SizedBox(width: 28, child: Text('${i + 1}.', style: TextStyle(color: cs.outline))),
              Expanded(
                  child: Text(top[i].name,
                      overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
              Text(scoreLabels(state, game, top[i]).$1, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              Text(scoreLabels(state, game, top[i]).$2, style: TextStyle(color: cs.outline)),
            ]),
          ),
      ]),
    );
  }
}

/// Title, how to play, the Start button and the leaderboard.
class GameIntro extends StatelessWidget {
  final AppState state;
  final GameId game;
  final IconData icon;
  final String title, text;
  final VoidCallback? onStart;
  const GameIntro(
      {super.key,
      required this.state,
      required this.game,
      required this.icon,
      required this.title,
      required this.text,
      required this.onStart});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 8),
        Icon(icon, size: 62, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 8),
        Text(title, textAlign: TextAlign.center, style: headingStyle(context, state.lang, 44)),
        const SizedBox(height: 8),
        Text(text, textAlign: TextAlign.center),
        const SizedBox(height: 20),
        BigButton(state.t('start_game'), onStart),
        const SizedBox(height: 20),
        ScoreBoard(state: state, game: game),
      ]);
}

/// The result of one play, a box for the player's name, and the leaderboard.
class GameEnd extends StatefulWidget {
  final AppState state;
  final GameId game;
  final IconData icon;
  final String headline, result, detail;
  final Score Function(String name) score;
  final VoidCallback onAgain;
  const GameEnd(
      {super.key,
      required this.state,
      required this.game,
      required this.icon,
      required this.headline,
      required this.result,
      required this.detail,
      required this.score,
      required this.onAgain});

  @override
  State<GameEnd> createState() => _GameEndState();
}

class _GameEndState extends State<GameEnd> {
  final _name = TextEditingController();
  Score? _mine; // set once the score is saved

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty || _mine != null) return;
    FocusScope.of(context).unfocus();
    final score = widget.score(name);
    widget.state.boards[widget.game]!.add(score);
    setState(() => _mine = score);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final state = widget.state;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 8),
      Icon(widget.icon, size: 62, color: cs.primary),
      const SizedBox(height: 8),
      Text(widget.headline, textAlign: TextAlign.center, style: headingStyle(context, state.lang, 38)),
      const SizedBox(height: 6),
      Text(widget.result, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
      Text(widget.detail, textAlign: TextAlign.center, style: TextStyle(color: cs.outline)),
      const SizedBox(height: 18),
      if (_mine == null) ...[
        TextField(
          controller: _name,
          maxLength: 16,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(
              labelText: state.t('your_name'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16))),
        ),
        BigButton(state.t('save_score'), _save),
        const SizedBox(height: 16),
      ],
      ScoreBoard(state: state, game: widget.game, mine: _mine),
      const SizedBox(height: 16),
      SizedBox(
          height: 52,
          child: OutlinedButton.icon(
              onPressed: widget.onAgain, icon: const Icon(Icons.replay_rounded), label: Text(state.t('play_again')))),
    ]);
  }
}

/// A leaf photo with rounded corners.
class LeafPhoto extends StatelessWidget {
  final String asset;
  const LeafPhoto(this.asset, {super.key});

  @override
  Widget build(BuildContext context) => ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Image.asset(asset, fit: BoxFit.cover, width: double.infinity, height: double.infinity));
}

/// One answer button. After the answer is shown, the right one turns green and a wrong pick orange.
class ChoiceButton extends StatelessWidget {
  final String text;
  final bool right, picked, revealed, waiting;
  final VoidCallback? onTap;
  const ChoiceButton(
      {super.key,
      required this.text,
      required this.right,
      required this.picked,
      required this.revealed,
      this.waiting = false,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    var border = cs.outlineVariant;
    var fill = cs.surfaceContainerLow;
    IconData? icon;
    if (revealed && right) {
      border = StatusColors.healthy(context);
      icon = Icons.check_circle_rounded;
    } else if (revealed && picked) {
      border = StatusColors.disease(context);
      icon = Icons.cancel_rounded;
    }
    if (picked && (revealed || waiting)) fill = border.withValues(alpha: .14);
    if (picked && waiting) border = cs.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: fill,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18), side: BorderSide(color: border, width: 1.6)),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(children: [
              Expanded(child: Text(text, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600))),
              if (icon != null) Icon(icon, color: border),
            ]),
          ),
        ),
      ),
    );
  }
}
