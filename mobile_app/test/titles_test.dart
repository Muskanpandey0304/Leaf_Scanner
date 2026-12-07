import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scanner/models.dart';
import 'package:leaf_scanner/titles.dart';

void main() {
  test('a bracket that only repeats the plant is dropped', () {
    expect(headingName('Black spot (rose)', ['Rose']), 'Black spot');
    expect(headingName('Northern leaf blight (corn)', ['Corn / maize']), 'Northern leaf blight');
    expect(headingName('Bacterial spot (pepper)', ['Bell pepper']), 'Bacterial spot');
    expect(headingName('अगेता झुलसा (टमाटर)', ['टमाटर', 'Tomato']), 'अगेता झुलसा');
  });

  test('brackets that say something else stay', () {
    expect(headingName('Citrus greening (HLB)', ['Citrus']), 'Citrus greening (HLB)');
    expect(headingName('Panama disease (Fusarium wilt, banana)', ['Banana']), 'Panama disease (Fusarium wilt)');
    expect(headingName('Apple scab', ['Apple']), 'Apple scab');
  });

  test('knows when the name already says the plant', () {
    expect(namesPlant('Black spot', ['Rose']), isFalse);
    expect(namesPlant('Apple scab', ['Apple']), isTrue);
    expect(namesPlant('गुलाब का काला धब्बा रोग', ['गुलाब', 'Rose']), isTrue);
    expect(namesPlant('आंब्यावरील भुरी रोग', ['आंबा', 'Mango']), isTrue);
    expect(namesPlant('अगेता झुलसा', ['टमाटर', 'Tomato']), isFalse);
    expect(namesPlant('लिंबावरील काळे ठिपके रोग', ['लिंबूवर्गीय फळे', 'Citrus']), isTrue);
    expect(namesPlant('नींबू का काला धब्बा रोग', ['नींबू वर्गीय फल', 'Citrus']), isTrue);
    expect(namesPlant('Yellow leaf', ['Money plant']), isFalse);
  });

  test('confidence bands: sure from 70 percent', () {
    expect(const Candidate('x', .70).band, 'high');
    expect(const Candidate('x', .69).band, 'medium');
    expect(const Candidate('x', .49).band, 'low');
  });

  test('ticked steps are saved with the scan', () {
    final r = ScanRecord(id: '1', imagePath: 'a.jpg', time: DateTime(2026), top: const [Candidate('x', .9)]);
    r.done.addAll([2, 0]);
    expect(ScanRecord.fromJson(r.toJson()).done, {0, 2});
    final old = r.toJson()..remove('dn'); // scans saved by the previous version
    expect(ScanRecord.fromJson(old).done, isEmpty);
  });

  // Lists the names where the voice will add the "Plant:" line, to spot any that would say it twice.
  test('every disease name in the three languages gives a usable heading', () {
    for (final f in ['knowledge.json', 'knowledge_hi.json', 'knowledge_mr.json']) {
      final kb = Knowledge.parse(File('assets/$f').readAsStringSync());
      final adds = <String>[];
      var total = 0;
      for (final i in kb.supported.where((i) => i.kind == 'disease')) {
        final name = headingName(i.title, [i.cropName, i.crop]);
        expect(name, isNotEmpty, reason: i.id);
        total++;
        if (!namesPlant(name, [i.cropName, i.crop])) adds.add('$name [${i.cropName}]');
      }
      // ignore: avoid_print
      print('$f: $total names, plant line added for ${adds.length}');
      if (f != 'knowledge.json') {
        // ignore: avoid_print
        print(adds.join(' | '));
      }
    }
  });
}
