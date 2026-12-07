import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scanner/speech_text.dart';

void main() {
  test('removes Latin scientific names in brackets for Hindi and Marathi', () {
    expect(cleanForSpeech('फफूंद (Venturia inaequalis), ठंडे मौसम में फैलती है।', 'hi'), 'फफूंद, ठंडे मौसम में फैलती है।');
    expect(cleanForSpeech('बुरशी (Colletotrichum) पसरते.', 'mr'), 'बुरशी पसरते.');
  });

  test('keeps brackets text in English but removes the brackets', () {
    expect(cleanForSpeech('Powdery mildew (mango)', 'en'), 'Powdery mildew, mango,');
  });

  test('slashes and semicolons become pauses', () {
    expect(cleanForSpeech('Corn / maize', 'en'), 'Corn, maize');
    expect(cleanForSpeech('Pick off by hand; wash with water', 'en'), 'Pick off by hand. wash with water');
  });

  test('English and Marathi sentences end with a full stop', () {
    expect(speechSentence('Water at the base', 'en'), 'Water at the base.');
    expect(speechSentence('पाणी मुळाजवळ द्या.', 'mr'), 'पाणी मुळाजवळ द्या.');
    expect(speechSentence('Powdery mildew (mango)', 'en'), 'Powdery mildew, mango.');
    expect(speechSentence('', 'en'), '');
  });

  test('Hindi phrase has no full stop, so the voice does not pause long', () {
    expect(speechPhrase('पानी जड़ में दें।', 'hi'), 'पानी जड़ में दें');
    expect(speechPhrase('यह फफूंद का रोग है। गरम मौसम में फैलता है।', 'hi'), 'यह फफूंद का रोग है, गरम मौसम में फैलता है');
    expect(speechPhrase('', 'hi'), '');
  });

  test('chunks: the first phrase alone, nothing lost, long Hindi text cut at commas', () {
    final hindi = joinSpeech(['गुलाब का काला धब्बा रोग', for (var i = 0; i < 12; i++) 'गिरी हुई पत्तियाँ साफ़ करें'], 'hi');
    final pieces = speechChunks(hindi);
    expect(pieces.first, 'गुलाब का काला धब्बा रोग,');
    expect(pieces.join(' '), hindi);
    expect(pieces.length, greaterThan(2));
    for (final p in pieces) {
      expect(p.length, lessThanOrEqualTo(140));
    }
    expect(speechChunks('Black spot. Use 2.5 g per litre.'), ['Black spot.', 'Use 2.5 g per litre.']);
    expect(speechChunks(''), isEmpty);
  });

  test('joinSpeech: full stops for English and Marathi, commas for Hindi', () {
    expect(joinSpeech(['Likely: Rust (rose)', '', 'What to do', 'Clear fallen leaves.'], 'en'),
        'Likely: Rust, rose. What to do. Clear fallen leaves.');
    expect(joinSpeech(['गुलाब का रतुआ रोग', 'क्या करें', 'गिरी हुई पत्तियाँ साफ़ करें'], 'hi'),
        'गुलाब का रतुआ रोग, क्या करें, गिरी हुई पत्तियाँ साफ़ करें.');
    expect(joinSpeech(['गुलाबावरील तांबेरा रोग', 'काय करावे'], 'mr'), 'गुलाबावरील तांबेरा रोग. काय करावे.');
    expect(joinSpeech(['', ''], 'hi'), '');
  });
}
