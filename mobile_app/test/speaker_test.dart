import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scanner/speaker.dart';

// Stands in for the phone's voice engine and writes down what it is asked to do.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_tts');
  final calls = <String>[];

  Map<String, String> voice(String name, String locale, {bool network = false, String features = ''}) =>
      {'name': name, 'locale': locale, 'network_required': network ? '1' : '0', 'features': features};
  final usual = [
    voice('hi-in-x-hia-network', 'hi-IN', network: true),
    voice('hi-in-x-hib-local', 'hi-IN', features: 'notInstalled'),
    voice('hi-IN-language', 'hi-IN'),
    voice('hi-in-x-hic-local', 'hi-IN'),
    voice('en-us-x-iol-local', 'en-US'),
    voice('mr-in-x-mra-local', 'mr-IN'),
  ];
  var voices = usual;

  setUp(() {
    voices = usual;
    calls.clear();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
      final a = c.arguments;
      calls.add(switch (c.method) {
        'speak' => 'speak ${a is Map ? a['text'] : a}',
        'setVolume' => 'volume $a',
        'setLanguage' => 'language $a',
        'setVoice' => 'voice ${(a as Map)['name']}',
        _ => c.method,
      });
      return c.method == 'getVoices' ? voices : 1;
    });
  });

  /// What the engine sends back when it has finished one piece.
  Future<void> finishOne() => binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter_tts', const StandardMethodCodec().encodeMethodCall(const MethodCall('speak.onComplete', true)), (_) {});

  List<String> spoken() => calls.where((c) => c.startsWith('speak ')).toList();

  const text = 'काला धब्बा रोग, पत्तियों पर काले धब्बे, गिरी हुई पत्तियाँ साफ़ करें.';

  test('the heading goes first, and Stop stays until the last piece is read', () async {
    final s = Speaker();
    expect(await s.speak(text, 'hi'), SpeakResult.ok);
    expect(spoken().first, 'speak काला धब्बा रोग,');
    expect(spoken().length, greaterThan(1));
    for (var i = spoken().length; i > 0; i--) {
      expect(s.speaking.value, isTrue);
      await finishOne();
    }
    expect(s.speaking.value, isFalse);
  });

  test('a prepared voice is not set up again when Listen is tapped', () async {
    final s = Speaker();
    await s.prepare('hi');
    // the warm-up word is read at no volume
    final at = calls.indexOf('speak ठीक');
    expect([calls[at - 1], calls[at + 1]], ['volume 0.0', 'volume 1.0']);
    calls.clear();
    await s.speak(text, 'hi');
    expect(calls.first, 'stop');
    expect(calls[1], 'speak काला धब्बा रोग,');
  });

  test('changing the language sets the voice up again', () async {
    final s = Speaker();
    await s.speak('Black spot.', 'en');
    calls.clear();
    await s.speak(text, 'hi');
    expect(calls, contains('language hi-IN'));
  });

  test('a downloaded voice is used, even if an internet one had been chosen', () async {
    final s = Speaker();
    expect(await s.speak(text, 'hi', voice: 'hi-in-x-hia-network'), SpeakResult.ok);
    expect(calls, contains('voice hi-in-x-hic-local'));
  });

  test('a downloaded voice that was chosen is kept', () async {
    final s = Speaker();
    await s.speak(text, 'hi', voice: 'hi-IN-language');
    expect(calls, contains('voice hi-IN-language'));
  });

  test('English falls back to another country\'s downloaded voice', () async {
    final s = Speaker();
    await s.speak('Black spot.', 'en');
    expect(calls, containsAll(['language en-US', 'voice en-us-x-iol-local']));
  });

  test('Marathi is left to the phone', () async {
    final s = Speaker();
    expect(await s.speak('काळे ठिपके.', 'mr'), SpeakResult.ok);
    expect(calls.where((c) => c.startsWith('voice ')), isEmpty);
  });

  test('no downloaded Hindi voice: says so once, and sends no warm-up', () async {
    voices = [voice('hi-in-x-hia-network', 'hi-IN', network: true)];
    final s = Speaker();
    await s.prepare('hi');
    expect(spoken(), isEmpty);
    expect(await s.speak(text, 'hi'), SpeakResult.slowVoice);
    expect(await s.speak(text, 'hi'), SpeakResult.ok);
  });

  test('stop right after Listen reads nothing', () async {
    final s = Speaker();
    final reading = s.speak(text, 'hi');
    await s.stop();
    await reading;
    expect(spoken(), isEmpty);
    expect(s.speaking.value, isFalse);
  });

  test('no warm-up word once Listen has been tapped', () async {
    final s = Speaker();
    final preparing = s.prepare('hi');
    await s.speak(text, 'hi');
    await preparing;
    expect(calls, isNot(contains('speak ठीक')));
    expect(calls, isNot(contains('volume 0.0')));
  });
}
