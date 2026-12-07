import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'speech_text.dart';

/// [slowVoice]: it is being read, but by a voice that has to ask the internet.
enum SpeakResult { ok, slowVoice, noVoice, error }

/// A voice installed on the phone for one language.
class VoiceOption {
  final String name;
  final String locale;
  final bool offline; // downloaded on the phone, needs no internet
  const VoiceOption(this.name, this.locale, this.offline);
}

/// Reads text aloud with the phone's own text-to-speech engine (works offline when the voice is installed).
class Speaker {
  final FlutterTts _tts = FlutterTts();
  final ValueNotifier<bool> speaking = ValueNotifier(false);

  Future<void>? _starting;
  Future<void> _busy = Future.value(); // one change of voice at a time
  (String, String?)? _set; // the language and voice the phone is set to now
  List<VoiceOption>? _all; // every voice on the phone, read once
  bool _online = false; // the voice in use has to ask the internet
  final _warned = <String>{}; // languages whose slow voice was already pointed out
  String voiceInUse = ''; // the phone's own name for it, shown in the voice menu
  int _turn = 0; // goes up with every speak() and stop(), so that an older one gives way
  int _waiting = 0; // pieces still to be read

  static const _locales = {
    'en': ['en-IN', 'en-US', 'en-GB'],
    'hi': ['hi-IN'],
    'mr': ['mr-IN'],
  };
  static const _warmUp = {'en': 'ok', 'hi': 'ठीक', 'mr': 'ठीक'};

  Future<void> _init() => _starting ??= _start();

  Future<void> _start() async {
    _tts.setCompletionHandler(() {
      if (_waiting > 0 && --_waiting == 0) speaking.value = false;
    });
    _tts.setErrorHandler((_) {
      _waiting = 0;
      speaking.value = false;
    });
    await _tts.setQueueMode(1); // pieces wait their turn instead of cutting each other off
    await _tts.setSpeechRate(0.45); // a little slower than the default, easier to follow
    await _tts.setPitch(1.0);
  }

  Future<String?> _pickLocale(String lang) async {
    for (final l in _locales[lang] ?? const <String>[]) {
      final ok = await _tts.isLanguageAvailable(l);
      if (ok == true || ok == 1) return l;
    }
    return null;
  }

  /// The voice to read [lang] with: the [chosen] one if it works without internet, otherwise the best
  /// one that does. Null means leave it to the phone.
  static VoiceOption? bestVoice(List<VoiceOption> all, String lang, String? chosen) {
    final here = all.where((v) => v.offline && v.locale.toLowerCase().startsWith(lang)).toList();
    for (final v in here) {
      if (v.name == chosen) return v;
    }
    // Marathi starts at once with the phone's own default voice, so that is left alone
    if (lang == 'mr') return null;
    for (final locale in _locales[lang] ?? const <String>[]) {
      for (final v in here) {
        if (v.locale.toLowerCase() == locale.toLowerCase()) return v; // the list has "-local" ones first
      }
    }
    return null;
  }

  Future<List<VoiceOption>> _readVoices() async {
    final out = <VoiceOption>[];
    try {
      for (final v in (await _tts.getVoices) as List) {
        final m = Map<String, dynamic>.from(v as Map);
        final name = '${m['name']}';
        final online = name.toLowerCase().contains('network') || '${m['network_required']}' == '1';
        final missing = '${m['features']}'.contains('notInstalled');
        out.add(VoiceOption(name, '${m['locale']}'.replaceAll('_', '-'), !online && !missing));
      }
    } catch (_) {
      return const [];
    }
    int rank(VoiceOption v) => v.name.endsWith('-local') ? 0 : 1;
    return out..sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : a.name.compareTo(b.name));
  }

  /// Sets the phone to [lang] and [voice], if it is not already. False when there is no such voice.
  Future<bool> _use(String lang, String? voice) {
    final done = _busy.then((_) async {
      await _init();
      if (_set == (lang, voice)) return true;
      final all = _all ??= await _readVoices();
      final best = bestVoice(all, lang, voice);
      final loc = best?.locale ?? await _pickLocale(lang);
      if (loc == null) return false;
      _set = null;
      await _tts.setLanguage(loc);
      if (best != null) await _tts.setVoice({'name': best.name, 'locale': best.locale});
      final here = all.where((v) => v.locale.toLowerCase().startsWith(lang));
      _online = best == null && here.isNotEmpty && !here.any((v) => v.offline);
      voiceInUse = best?.name ?? loc;
      _set = (lang, voice);
      return true;
    });
    _busy = done.then((_) {}, onError: (_) {});
    return done;
  }

  /// Gets the voice ready before it is asked for, so that speech starts at once.
  Future<void> prepare(String lang, {String? voice}) async {
    final turn = _turn;
    try {
      if (speaking.value || _set == (lang, voice)) return;
      // not for an internet voice: its warm-up could still be waiting when Listen is tapped
      if (!await _use(lang, voice) || turn != _turn || _online) return;
      // A silent word makes the phone load the voice now rather than at the first tap. The three
      // calls go out together, so nothing else can be read while the volume is down.
      await Future.wait([_tts.setVolume(0), _tts.speak(_warmUp[lang] ?? 'ok'), _tts.setVolume(1)]);
    } catch (_) {
      _forget();
    }
  }

  /// Reads [text] in [lang] ('en', 'hi' or 'mr'). [voice] is the name of a phone voice (null = phone default).
  /// Returns as soon as the phone has the text; [speaking] stays true until it has been read.
  Future<SpeakResult> speak(String text, String lang, {String? voice}) async {
    final turn = ++_turn;
    try {
      if (!await _use(lang, voice)) return SpeakResult.noVoice;
      await _tts.stop();
      if (turn != _turn) return SpeakResult.ok; // stopped, or asked to read something else
      final pieces = speechChunks(text);
      _waiting = pieces.length;
      speaking.value = pieces.isNotEmpty;
      // all handed over at once: the phone reads one piece while it gets the next ready
      await Future.wait([for (final piece in pieces) _tts.speak(piece)]);
      return _online && _warned.add(lang) ? SpeakResult.slowVoice : SpeakResult.ok;
    } catch (_) {
      _forget();
      _waiting = 0;
      speaking.value = false;
      return SpeakResult.error;
    }
  }

  Future<void> stop() async {
    final turn = ++_turn;
    _waiting = 0;
    try {
      await _tts.stop();
    } catch (_) {}
    if (turn == _turn) speaking.value = false;
  }

  /// After an error, set everything up afresh next time.
  void _forget() {
    _starting = null;
    _set = null;
    _all = null;
  }

  /// The downloaded voices for [lang]. Reads the list again, so a voice just installed shows up.
  Future<List<VoiceOption>> voices(String lang) async {
    try {
      await _init();
      final all = _all = await _readVoices();
      _set = null;
      return all.where((v) => v.offline && v.locale.toLowerCase().startsWith(lang)).toList();
    } catch (_) {
      return const [];
    }
  }
}
