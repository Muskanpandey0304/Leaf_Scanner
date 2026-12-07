import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

/// A built-in leaf photo for the games, whose real condition is known. None of them was used to
/// train the model. Credits are in assets/samples/CREDITS.txt.
class Sample {
  final String file, id;
  final double focusX, focusY; // where "Zoom Mystery" starts, as fractions of the photo
  const Sample(this.file, this.id, {this.focusX = .5, this.focusY = .5});

  factory Sample.fromJson(Map<String, dynamic> j) {
    final focus = (j['focus'] as List?) ?? const [.5, .5];
    return Sample(j['file'] as String, j['id'] as String,
        focusX: (focus[0] as num).toDouble(), focusY: (focus[1] as num).toDouble());
  }

  String get asset => 'assets/samples/$file';
}

Future<List<Sample>> loadSamples() async {
  final list = jsonDecode(await rootBundle.loadString('assets/samples/samples.json')) as List;
  return [for (final e in list) Sample.fromJson(e as Map<String, dynamic>)];
}

/// The model works with files, so the photo is copied out of the app first.
Future<String> sampleFile(Sample s) async {
  final data = await rootBundle.load(s.asset);
  final f = File('${(await getTemporaryDirectory()).path}/${s.file}');
  f.writeAsBytesSync(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
  return f.path;
}
