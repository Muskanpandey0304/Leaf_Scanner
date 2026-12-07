import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import 'classifier.dart';
import 'game.dart';
import 'history_store.dart';
import 'models.dart';
import 'speaker.dart';
import 'strings.dart';

/// Lets a screen know when the one on top of it is closed.
final RouteObserver<ModalRoute<void>> routeObserver = RouteObserver<ModalRoute<void>>();

/// Everything the screens share: the model, knowledge base, scan history and language.
class AppState {
  final Classifier classifier;
  final Map<String, Knowledge> _kbs;
  final HistoryStore history;
  final Strings ui;
  AppState(this.classifier, this._kbs, this.history, this.ui, [Map<String, String>? voices])
      : _voices = voices ?? {};

  /// Reads results aloud with the phone's text-to-speech voice.
  final Speaker speaker = Speaker();
  /// One leaderboard per game, kept on this phone.
  final Map<GameId, Leaderboard> boards = {for (final g in GameId.values) g: Leaderboard(g.file)};
  /// When each leaf photo was last shown, shared by all the games.
  final SeenPhotos seen = SeenPhotos();
  /// Which conditions each game has not shown yet.
  late final Deck aiDeck = Deck('deck', seen),
      listenDeck = Deck('deck_listen', seen),
      zoomDeck = Deck('deck_zoom', seen),
      memoryDeck = Deck('deck_memory', seen);
  final Map<String, String> _voices; // language -> chosen phone voice name

  String? voiceFor(String lang) => _voices[lang];

  Future<void> setVoice(String lang, String? name) async {
    if (name == null) {
      _voices.remove(lang);
    } else {
      _voices[lang] = name;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      await File('${dir.path}/voices.json').writeAsString(jsonEncode(_voices));
    } catch (_) {}
  }

  String get lang => ui.lang;
  /// Tells open screens that the language changed.
  late final ValueNotifier<String> language = ValueNotifier(ui.lang);
  Knowledge get kb => _kbs[ui.lang] ?? _kbs['en']!;
  String t(String key, [Map<String, String> args = const {}]) => ui.t(key, args);

  Future<void> setLang(String l) async {
    ui.lang = l;
    language.value = l;
    try {
      final dir = await getApplicationDocumentsDirectory();
      await File('${dir.path}/lang.txt').writeAsString(l);
    } catch (_) {}
  }

  static Future<AppState> load() async {
    final kbs = <String, Knowledge>{
      'en': Knowledge.parse(await rootBundle.loadString('assets/knowledge.json')),
      'hi': Knowledge.parse(await rootBundle.loadString('assets/knowledge_hi.json')),
      'mr': Knowledge.parse(await rootBundle.loadString('assets/knowledge_mr.json')),
    };
    var lang = 'en';
    try {
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/lang.txt');
      if (await f.exists()) {
        final v = (await f.readAsString()).trim();
        if (Strings.languages.containsKey(v)) lang = v;
      }
    } catch (_) {}
    final voices = <String, String>{};
    try {
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/voices.json');
      if (await f.exists()) {
        (jsonDecode(await f.readAsString()) as Map<String, dynamic>).forEach((k, v) => voices[k] = '$v');
      }
    } catch (_) {}
    final classifier = await Classifier.load();
    final history = await HistoryStore.open();
    final state = AppState(classifier, kbs, history, await Strings.load(lang), voices);
    for (final board in state.boards.values) {
      await board.load();
    }
    await state.seen.load();
    for (final deck in [state.aiDeck, state.listenDeck, state.zoomDeck, state.memoryDeck]) {
      await deck.load();
    }
    return state;
  }
}
