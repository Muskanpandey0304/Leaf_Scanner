import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scanner/dex.dart';
import 'package:leaf_scanner/game.dart';
import 'package:leaf_scanner/models.dart';
import 'package:leaf_scanner/samples.dart';

void main() {
  final kb = Knowledge.parse(File('assets/knowledge.json').readAsStringSync());
  final samples = [
    for (final e in jsonDecode(File('assets/samples/samples.json').readAsStringSync()) as List)
      Sample.fromJson(e as Map<String, dynamic>)
  ];

  test('every sample photo is there and has a known condition', () {
    final supported = kb.supported.map((i) => i.id).toSet();
    expect(samples.length, greaterThanOrEqualTo(20));
    for (final s in samples) {
      expect(File(s.asset).existsSync(), isTrue, reason: s.file);
      expect(supported, contains(s.id));
    }
  });

  test('every condition has at least two photos, and there are enough healthy ones for the speed round', () {
    for (final id in samples.map((s) => s.id).toSet()) {
      expect(samples.where((s) => s.id == id).length, greaterThanOrEqualTo(2), reason: id);
    }
    expect(samples.where((s) => kb.of(s.id).kind == 'healthy').length, greaterThanOrEqualTo(20));
    for (final s in samples) {
      expect(s.focusX, inInclusiveRange(0, 1), reason: s.file);
      expect(s.focusY, inInclusiveRange(0, 1), reason: s.file);
    }
  });

  test('a game has 5 different leaves, each with 3 different choices including the right one', () {
    for (var seed = 0; seed < 200; seed++) {
      final game = makeGame(samples, kb, Random(seed));
      expect(game.length, 5);
      expect(game.map((r) => r.sample.id).toSet().length, 5);
      for (final r in game) {
        expect(r.choices.toSet().length, 3);
        expect(r.choices, contains(r.sample.id));
      }
    }
  });

  List<Sample> play(Deck deck, Random random) =>
      makeGame(samples, kb, random, deck: deck).map((r) => r.sample).toList();

  test('the next game never repeats a condition, and no photo comes back for 16 games', () {
    for (var seed = 0; seed < 300; seed++) {
      final random = Random(seed);
      final deck = Deck();
      final shown = <Sample>[];
      var before = <String>{};
      for (var game = 0; game < 40; game++) {
        final now = play(deck, random);
        final ids = now.map((s) => s.id).toSet();
        expect(ids.length, 5);
        expect(ids.intersection(before), isEmpty, reason: 'seed $seed, game $game');
        before = ids;
        shown.addAll(now);
      }
      expect(shown.take(80).map((s) => s.file).toSet().length, 80, reason: 'seed $seed');
    }
  });

  test('closing and reopening the app does not start the leaves over', () async {
    final folder = Directory.systemTemp.createTempSync('deck');
    addTearDown(() => folder.deleteSync(recursive: true));
    final shown = <String>[];
    for (var game = 0; game < 8; game++) {
      final seen = SeenPhotos(); // as after a restart
      await seen.load(folder);
      final deck = Deck('deck', seen);
      await deck.load(folder);
      shown.addAll(play(deck, Random(game)).map((s) => s.file));
    }
    expect(shown.toSet().length, 40);
  });

  test('Listen and Find: signs to read, and only one of four leaves can fit them', () {
    for (var seed = 0; seed < 500; seed++) {
      final game = makeListenGame(samples, kb, Random(seed));
      expect(game.length, 5);
      for (final r in game) {
        expect(kb.of(r.answer.id).signs, isNotEmpty);
        expect(hardToSee, isNot(contains(r.answer.id)));
        expect(r.choices.map((s) => s.id).toSet().length, 4);
        expect(r.choices.where((s) => s.file == r.answer.file).length, 1);
        for (final other in r.choices.where((s) => s.id != r.answer.id)) {
          expect(looksOf(other.id).intersection(looksOf(r.answer.id)), isEmpty,
              reason: '${r.answer.id} next to ${other.id}');
        }
      }
    }
  });

  test('Healthy or Sick: never three of a kind in a row', () {
    for (var seed = 0; seed < 300; seed++) {
      final deal = QuickDeal(samples, kb, Random(seed));
      final healthy = List.generate(60, (_) => kb.of(deal.next().id).kind == 'healthy');
      for (var i = 2; i < healthy.length; i++) {
        expect(healthy[i] == healthy[i - 1] && healthy[i] == healthy[i - 2], isFalse, reason: 'seed $seed, leaf $i');
      }
    }
  });

  test('Listen and Find: no photo appears twice in one game', () {
    for (var seed = 0; seed < 300; seed++) {
      final random = Random(seed);
      final deck = Deck();
      for (var game = 0; game < 40; game++) {
        final shown = [for (final r in makeListenGame(samples, kb, random, deck: deck)) ...r.choices.map((s) => s.file)];
        expect(shown.length, 20);
        expect(shown.toSet().length, 20, reason: 'seed $seed, game $game');
      }
    }
  });

  test('Healthy or Sick: about half healthy, and no photo twice before the others of its kind', () {
    final deal = QuickDeal(samples, kb, Random(1));
    final healthy = samples.where((s) => kb.of(s.id).kind == 'healthy').length;
    final shown = List.generate(2000, (_) => deal.next());
    final healthyShown = shown.where((s) => kb.of(s.id).kind == 'healthy').toList();
    expect(healthyShown.length, inInclusiveRange(900, 1100));
    expect(healthyShown.take(healthy).map((s) => s.file).toSet().length, healthy);
  });

  test('Zoom Mystery points fall from 100 to 20', () {
    expect(zoomPoints(0), 100);
    expect(zoomPoints(.5), 60);
    expect(zoomPoints(1), 20);
  });

  test('Memory Match: 12 cards, six pairs, one photo and one name each', () {
    for (var seed = 0; seed < 300; seed++) {
      final cards = makeMemory(samples, Random(seed));
      expect(cards.length, 12);
      expect(cards.where((c) => c.isPhoto).length, 6);
      for (final c in cards) {
        expect(cards.where(c.pairsWith).length, 1);
      }
      final ids = cards.map((c) => c.sample.id).toSet();
      expect(ids.length, 6);
      for (final group in memoryMixUps) {
        expect(ids.intersection(group).length, lessThanOrEqualTo(1), reason: '$group');
      }
    }
  });

  test('Memory Match: the next game has six other conditions, and photos are new for a long while', () {
    for (var seed = 0; seed < 300; seed++) {
      final random = Random(seed);
      final deck = Deck();
      var before = <String>{};
      final photos = <String>[];
      for (var game = 0; game < 30; game++) {
        final cards = makeMemory(samples, random, deck: deck).where((c) => c.isPhoto).toList();
        final ids = cards.map((c) => c.sample.id).toSet();
        expect(ids.length, 6, reason: 'seed $seed, game $game');
        expect(ids.intersection(before), isEmpty, reason: 'seed $seed, game $game');
        before = ids;
        photos.addAll(cards.map((c) => c.sample.file));
      }
      expect(photos.take(48).toSet().length, 48, reason: 'seed $seed');
    }
  });

  test('a photo shown in one game is not the next one shown in another', () {
    for (var seed = 0; seed < 100; seed++) {
      final random = Random(seed);
      final seen = SeenPhotos();
      final shown = <String>[
        ...makeGame(samples, kb, random, deck: Deck('a', seen)).map((r) => r.sample.file),
        ...makeGame(samples, kb, random, deck: Deck('b', seen)).map((r) => r.sample.file),
        ...makeMemory(samples, random, deck: Deck('c', seen)).where((c) => c.isPhoto).map((c) => c.sample.file),
      ];
      final quick = QuickDeal(samples, kb, random, seen);
      shown.addAll(List.generate(20, (_) => quick.next().file));
      expect(shown.toSet().length, shown.length, reason: 'seed $seed');
    }
  });

  test('leaderboard: fewer mistakes break a tie before time does', () {
    final board = Leaderboard()
      ..add(const Score('careless', 10, 0, 0, wrong: 4))
      ..add(const Score('careful', 10, 0, 0, wrong: 1));
    expect(board.top.map((s) => s.name), ['careful', 'careless']);
    expect(Score.fromJson(board.top.first.toJson()).wrong, 1);
    expect(Score.fromJson({'n': 'old', 'y': 3, 'a': 5, 's': 9}).wrong, 0); // saved by an earlier version
  });

  test('leaderboard: more right answers first, then the faster player, ten at most', () {
    final board = Leaderboard()
      ..add(const Score('slow4', 4, 5, 40))
      ..add(const Score('three', 3, 5, 5))
      ..add(const Score('fast4', 4, 4, 20));
    expect(board.top.map((s) => s.name), ['fast4', 'slow4', 'three']);
    for (var i = 0; i < 20; i++) {
      board.add(Score('p$i', 1, 5, 10));
    }
    expect(board.top.length, 10);
    board.clear();
    expect(board.top, isEmpty);
  });

  test('Leaf-dex counts sure results only, once each, and not ones marked wrong', () {
    ScanRecord scan(String id, double c, {String? feedback}) => ScanRecord(
        id: '$id$c', imagePath: 'x.jpg', time: DateTime(2026), top: [Candidate(id, c)], feedback: feedback);
    final found = foundInScans([
      scan('rose__black_spot', .96),
      scan('rose__black_spot', .99),
      scan('mango__healthy', .70),
      scan('rose__rust', .69), // not sure enough
      scan('citrus__canker', .95, feedback: 'no'),
      scan('diseased_unnamed', .95), // no named condition
      scan('unknown_plant', .99),
    ], kb);
    expect(found.keys.toSet(), {'rose__black_spot', 'mango__healthy'});
    expect(found['rose__black_spot']!.top.first.confidence, .96); // the newest one
  });
}
