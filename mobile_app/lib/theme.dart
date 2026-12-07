import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

/// Dark or light, as the user chose it. Dark is the default.
final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.dark);

Future<File> _themeFile() async => File('${(await getApplicationDocumentsDirectory()).path}/theme.txt');

Future<void> loadThemeMode() async {
  try {
    final f = await _themeFile();
    if (await f.exists() && (await f.readAsString()).trim() == 'light') themeMode.value = ThemeMode.light;
  } catch (_) {}
}

Future<void> toggleTheme() async {
  final light = themeMode.value == ThemeMode.dark;
  themeMode.value = light ? ThemeMode.light : ThemeMode.dark;
  try {
    await (await _themeFile()).writeAsString(light ? 'light' : 'dark');
  } catch (_) {}
}

/// Near-black with lime for dark; warm white with forest green for light.
ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  Color pick(int d, int l) => Color(dark ? d : l);
  final cs = ColorScheme.fromSeed(seedColor: const Color(0xFF1F5C3A), brightness: brightness).copyWith(
    primary: pick(0xFFC8F462, 0xFF1F5C3A),
    onPrimary: pick(0xFF090B0E, 0xFFFFFFFF),
    primaryContainer: pick(0xFF0D1813, 0xFFE5EDE1),
    onPrimaryContainer: pick(0xFFEBE7E0, 0xFF14231A),
    secondaryContainer: pick(0xFF1A2125, 0xFFE5EDE1),
    onSecondaryContainer: pick(0xFFEBE7E0, 0xFF14231A),
    surface: pick(0xFF090B0E, 0xFFF7F6F0),
    onSurface: pick(0xFFEBE7E0, 0xFF14231A),
    onSurfaceVariant: pick(0xFFC4C4BC, 0xFF3F4D43),
    surfaceContainerLowest: pick(0xFF07090B, 0xFFFFFFFF),
    surfaceContainerLow: pick(0xFF0F1413, 0xFFFFFFFF),
    surfaceContainer: pick(0xFF12161A, 0xFFFFFFFF),
    surfaceContainerHigh: pick(0xFF161B20, 0xFFF1F2EA),
    surfaceContainerHighest: pick(0xFF1B2126, 0xFFEAEDE3),
    outline: pick(0xFF9C9E97, 0xFF55645A),
    outlineVariant: pick(0xFF222B27, 0xFFDCE4D6),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: cs.surface,
    appBarTheme: AppBarTheme(
        backgroundColor: cs.surface, foregroundColor: cs.onSurface, elevation: 0, scrolledUnderElevation: 0),
  );
}

/// Colours that carry a meaning on the result screen.
class StatusColors {
  static bool _dark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
  static Color healthy(BuildContext c) => Theme.of(c).colorScheme.primary;
  static Color disease(BuildContext c) => Color(_dark(c) ? 0xFFFF9A5C : 0xFFA8471A);
  static Color unsure(BuildContext c) => Color(_dark(c) ? 0xFFFFC15C : 0xFF8A5A00);
  static Color unknown(BuildContext c) => Color(_dark(c) ? 0xFF9FB0BD : 0xFF4E6272);
}

/// The tall heading letters. The font has no Devanagari, so Hindi and Marathi use the normal bold font.
TextStyle headingStyle(BuildContext context, String lang, double size) {
  final base = Theme.of(context).textTheme.titleLarge!;
  return lang == 'en'
      ? base.copyWith(fontFamily: 'InstrumentSerif', fontSize: size, height: 1.08, fontWeight: FontWeight.w400)
      : base.copyWith(fontSize: size * .74, height: 1.3, fontWeight: FontWeight.w800);
}

/// A bordered card. Built on Material so that taps inside it show their ripple.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets margin;
  const AppCard({super.key, required this.child, this.margin = const EdgeInsets.only(bottom: 12)});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: margin,
      child: Material(
        color: cs.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: cs.outlineVariant)),
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );
  }
}
