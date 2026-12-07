import 'package:flutter/material.dart';

import '../app_state.dart';
import '../game.dart';
import '../theme.dart';
import 'game_common.dart';
import 'game_screen.dart';
import 'listen_game_screen.dart';
import 'memory_game_screen.dart';
import 'quick_game_screen.dart';
import 'zoom_game_screen.dart';

/// The list of games, each with its best score so far.
class GamesScreen extends StatefulWidget {
  final AppState state;
  const GamesScreen({super.key, required this.state});

  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  AppState get state => widget.state;

  Widget _game(GameId game, IconData icon, String title, String about, Widget Function() screen) {
    final cs = Theme.of(context).colorScheme;
    final top = state.boards[game]!.top;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: cs.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: cs.outlineVariant)),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen()));
            if (mounted) setState(() {}); // a new best score, or another language
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: cs.primaryContainer, shape: BoxShape.circle),
                child: Icon(icon, color: cs.primary, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(about, style: TextStyle(color: cs.outline)),
                  if (top.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                        state.t('best', {'t': '${top.first.name} · ${scoreLabels(state, game, top.first).$1}'}),
                        style: TextStyle(color: cs.primary, fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: cs.outline),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(state.t('games'), style: headingStyle(context, state.lang, 30))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
            child: Text(state.t('academy_sub'),
                style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 15)),
          ),
          _game(GameId.ai, Icons.sports_esports_outlined, state.t('game'), state.t('g_ai_sub'),
              () => GameScreen(state: state)),
          _game(GameId.listen, Icons.hearing_rounded, state.t('listen_game'), state.t('g_listen_sub'),
              () => ListenGameScreen(state: state)),
          _game(GameId.quick, Icons.bolt_rounded, state.t('quick_game'), state.t('g_quick_sub'),
              () => QuickGameScreen(state: state)),
          _game(GameId.zoom, Icons.zoom_in_rounded, state.t('zoom_game'), state.t('g_zoom_sub'),
              () => ZoomGameScreen(state: state)),
          _game(GameId.memory, Icons.grid_view_rounded, state.t('memory_game'), state.t('g_memory_sub'),
              () => MemoryGameScreen(state: state)),
        ]),
      ),
    );
  }
}
