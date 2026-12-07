// The games: what they ask, how they score, and the leaderboards that live on this phone only.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'samples.dart';

/// The five games. Each keeps its own leaderboard, in the named file.
enum GameId {
  ai('scores'),
  listen('scores_listen'),
  quick('scores_quick'),
  zoom('scores_zoom'),
  memory('scores_memory');

  final String file;
  const GameId(this.file);
}

// ---------------------------------------------------------------- questions

/// A leaf and three condition names: "Beat the AI" and "Zoom Mystery".
class Round {
  final Sample sample;
  final List<String> choices; // three class ids, one of them right
  Round(this.sample, this.choices);
}

List<Round> makeGame(List<Sample> samples, Knowledge kb, Random random, {int rounds = 5, Deck? deck}) => [
      for (final s in (deck ?? Deck()).deal(samples, random, rounds)) Round(s, _choices(s, samples, kb, random))
    ];

/// The right answer and two wrong ones, taken from the same plant where it has enough conditions.
List<String> _choices(Sample s, List<Sample> all, Knowledge kb, Random random) {
  final plant = kb.of(s.id).crop;
  final same = [
    for (final i in kb.supported)
      if (i.crop == plant && i.id != s.id) i.id
  ]..shuffle(random);
  final others = {
    for (final o in all)
      if (o.id != s.id && !same.contains(o.id)) o.id
  }.toList()
    ..shuffle(random);
  return [s.id, ...[...same, ...others].take(2)]..shuffle(random);
}

/// What a condition's leaf can look like in our photos. "Listen and Find" never puts two leaves
/// that share a look into one question, so only one photo fits the signs that are read out.
const _looks = <String, Set<String>>{
  'mango__anthracnose': {'spots', 'holes', 'yellow'}, // spots often have a yellow edge
  'mango__powdery_mildew': {'coating', 'curl'},
  'mango__sooty_mould': {'coating', 'dark'},
  'mango__die_back': {'dry', 'curl'},
  'mango__gall_midge': {'spots', 'holes', 'coating'},
  'mango__cutting_weevil': {'holes', 'dry'},
  'mango__bacterial_canker': {'spots', 'holes'},
  'rose__black_spot': {'spots', 'yellow'},
  'rose__rust': {'spots', 'yellow'},
  'rose__powdery_mildew': {'coating', 'curl'},
  'rose__insect_damage': {'holes'},
  'rose__mosaic_virus': {'yellow'},
  'rose__downy_mildew': {'spots', 'yellow'},
  'citrus__canker': {'spots', 'yellow'}, // spots with a yellow ring
  'citrus__greening': {'yellow', 'dry'}, // its signs mention twig die-back
  'citrus__leaf_curl': {'curl'},
  'citrus__pest_damage': {'holes', 'curl'},
  'money_plant__yellow_leaf': {'yellow'},
  'money_plant__healthy': {'yellow', 'dark'}, // some patched with yellow, some very dark
  'rose__healthy': {'dark'},
  'hibiscus__healthy': {'holes'}, // one photo has a small hole
};

Set<String> looksOf(String id) => _looks[id] ?? const {};

/// Our photos of these do not clearly show what their signs describe, so they are never asked.
const hardToSee = {'mango__bacterial_canker', 'mango__powdery_mildew', 'rose__downy_mildew'};

/// Four leaf photos for one description: "Listen and Find".
class ListenRound {
  final Sample answer;
  final List<Sample> choices; // four photos, one of them the answer
  ListenRound(this.answer, this.choices);
}

/// Only conditions with signs that can be seen are asked; the others can be wrong choices.
List<ListenRound> makeListenGame(List<Sample> samples, Knowledge kb, Random random, {int rounds = 5, Deck? deck}) {
  final askable = [
    for (final s in samples)
      if (kb.of(s.id).signs.isNotEmpty && !hardToSee.contains(s.id)) s
  ];
  return [
    for (final answer in (deck ?? Deck()).deal(askable, random, rounds))
      ListenRound(answer, _photoChoices(answer, samples, random))
  ];
}

List<Sample> _photoChoices(Sample answer, List<Sample> all, Random random) {
  final looks = looksOf(answer.id);
  final others = <String, List<Sample>>{};
  for (final s in all) {
    if (s.id != answer.id && looks.intersection(looksOf(s.id)).isEmpty) (others[s.id] ??= []).add(s);
  }
  final ids = others.keys.toList()..shuffle(random);
  return [answer, for (final id in ids.take(3)) others[id]![random.nextInt(others[id]!.length)]]..shuffle(random);
}

/// "Healthy or Sick?": an endless line of leaves, half of them healthy on average.
/// No photo comes back until the others of its kind have been seen.
class QuickDeal {
  final List<Sample> _healthy, _sick;
  final Random _random;
  final _healthyLeft = <Sample>[], _sickLeft = <Sample>[];

  QuickDeal(List<Sample> samples, Knowledge kb, this._random)
      : _healthy = samples.where((s) => kb.of(s.id).kind == 'healthy').toList(),
        _sick = samples.where((s) => kb.of(s.id).kind != 'healthy').toList();

  Sample next() {
    final healthy = _random.nextBool();
    final left = healthy ? _healthyLeft : _sickLeft;
    if (left.isEmpty) left.addAll([...(healthy ? _healthy : _sick)]..shuffle(_random));
    return left.removeLast();
  }
}

/// "Zoom Mystery": 100 points for an instant right answer, 20 once the whole leaf is showing.
int zoomPoints(double zoomedOut) => (100 - 80 * zoomedOut.clamp(0, 1)).round();

/// Conditions whose name says what the eye sees, so pairs can be found without being an expert.
const memoryPool = [
  'rose__black_spot',
  'rose__rust',
  'rose__powdery_mildew',
  'rose__insect_damage',
  'rose__mosaic_virus',
  'rose__healthy',
  'citrus__leaf_curl',
  'money_plant__yellow_leaf',
  'money_plant__healthy',
  'mango__die_back',
  'mango__cutting_weevil',
  'mango__sooty_mould',
];

/// Two of the pool that are too easy to mix up are never in the same game.
const _mixUps = [
  {'rose__powdery_mildew', 'mango__sooty_mould'},
  {'rose__insect_damage', 'mango__cutting_weevil'},
];

class MemoryCard {
  final Sample sample;
  final bool isPhoto; // otherwise it shows the name
  const MemoryCard(this.sample, this.isPhoto);

  bool pairsWith(MemoryCard other) => sample.id == other.sample.id && isPhoto != other.isPhoto;
}

/// "Memory Match": a shuffled photo card and name card for each of [pairs] conditions.
List<MemoryCard> makeMemory(List<Sample> samples, Random random, {int pairs = 6}) {
  final picked = <String>[];
  for (final id in [...memoryPool]..shuffle(random)) {
    if (picked.length == pairs) break;
    if (!_mixUps.any((m) => m.contains(id) && m.any(picked.contains))) picked.add(id);
  }
  final cards = <MemoryCard>[];
  for (final id in picked) {
    final own = samples.where((s) => s.id == id).toList();
    final sample = own[random.nextInt(own.length)];
    cards
      ..add(MemoryCard(sample, true))
      ..add(MemoryCard(sample, false));
  }
  return cards..shuffle(random);
}

/// Hands out a quiz's leaves like a pack of cards: a game never asks about a condition that was
/// in the game before it, and a condition comes back only after the others have had their turn,
/// then with another photo. The pack is saved on the phone, so closing the app does not start it over.
class Deck {
  final String name; // of the file it is saved in
  Deck([this.name = 'deck']);

  List<String> _left = []; // conditions still waiting for their turn, next one first
  List<String> _last = []; // conditions of the previous game
  Map<String, int> _turns = {}; // per condition, counts on to its next photo
  File? _file;

  Future<void> load([Directory? folder]) async {
    try {
      _file = File('${(folder ?? await getApplicationDocumentsDirectory()).path}/$name.json');
      if (await _file!.exists()) {
        final j = jsonDecode(await _file!.readAsString()) as Map<String, dynamic>;
        _left = (j['left'] as List).cast<String>().toList();
        _last = (j['last'] as List).cast<String>().toList();
        _turns = Map<String, int>.from(j['turns'] as Map? ?? {});
      }
    } catch (_) {
      // unreadable file: start a new pack
    }
  }

  List<Sample> deal(List<Sample> samples, Random random, int count) {
    final photos = <String, List<Sample>>{};
    for (final s in samples) {
      (photos[s.id] ??= []).add(s);
    }
    final hand = _left.where(photos.containsKey).take(count).toList();
    _left.removeWhere(hand.contains);
    if (hand.length < count) {
      // The pack is used up: shuffle a new one, keeping the previous game's conditions for later.
      final fresh = photos.keys.where((f) => !hand.contains(f)).toList()..shuffle(random);
      final next = fresh.where((f) => !_last.contains(f)).take(count - hand.length).toList();
      hand.addAll(next);
      _left = fresh.where((f) => !next.contains(f)).toList();
    }
    _last = hand;
    final leaves = <Sample>[];
    for (final id in hand) {
      final own = photos[id]!;
      final turn = _turns.update(id, (t) => t + 1, ifAbsent: () => random.nextInt(own.length));
      leaves.add(own[turn % own.length]);
    }
    try {
      _file?.writeAsStringSync(jsonEncode({'left': _left, 'last': _last, 'turns': _turns}));
    } catch (_) {}
    return leaves;
  }
}

// ---------------------------------------------------------------- scores

class Score {
  final String name;
  final int you; // right answers or points: more is better
  final int wrong; // mistakes: fewer is better
  final double seconds; // time taken: less is better
  final int ai; // the model's score in "Beat the AI"
  const Score(this.name, this.you, this.ai, this.seconds, {this.wrong = 0});

  Map<String, dynamic> toJson() => {'n': name, 'y': you, 'a': ai, 's': seconds, 'w': wrong};
  factory Score.fromJson(Map<String, dynamic> j) => Score(
      j['n'] as String, (j['y'] as num).toInt(), (j['a'] as num).toInt(), (j['s'] as num).toDouble(),
      wrong: (j['w'] as num?)?.toInt() ?? 0);
}

class Leaderboard {
  final String name; // of the file it is saved in
  Leaderboard([this.name = 'scores']);

  final List<Score> _all = [];
  File? _file;

  Future<void> load() async {
    try {
      _file = File('${(await getApplicationDocumentsDirectory()).path}/$name.json');
      if (await _file!.exists()) {
        final list = jsonDecode(await _file!.readAsString()) as List;
        _all.addAll(list.map((e) => Score.fromJson(e as Map<String, dynamic>)));
      }
    } catch (_) {
      // unreadable file: start with an empty board
    }
  }

  /// The ten best: higher score first, then fewer mistakes, then less time.
  List<Score> get top => ([..._all]
        ..sort((a, b) => a.you != b.you
            ? b.you - a.you
            : a.wrong != b.wrong
                ? a.wrong - b.wrong
                : a.seconds.compareTo(b.seconds)))
      .take(10)
      .toList();

  void add(Score s) {
    _all.add(s);
    _save();
  }

  void clear() {
    _all.clear();
    _save();
  }

  void _save() {
    try {
      _file?.writeAsStringSync(jsonEncode(_all.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }
}
