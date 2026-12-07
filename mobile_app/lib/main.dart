import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'screens/home_screen.dart';
import 'splash.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadThemeMode(); // before the first frame, so the right colours show at once
  runApp(const LeafScannerApp());
}

class LeafScannerApp extends StatelessWidget {
  const LeafScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeMode,
      builder: (_, mode, __) => MaterialApp(
        title: 'Leaf Scanner',
        debugShowCheckedModeBanner: false,
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        themeMode: mode,
        navigatorObservers: [routeObserver],
        // keeps the phone's status bar icons readable on our background
        builder: (context, child) {
          final dark = Theme.of(context).brightness == Brightness.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Theme.of(context).colorScheme.surface,
              systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            ),
            child: child!,
          );
        },
        home: const _Start(),
      ),
    );
  }
}

/// Loads the model, then plays the opening animation, then shows the home screen.
/// Loading comes first because creating the model session would make the animation stutter.
class _Start extends StatefulWidget {
  const _Start();

  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> {
  AppState? _state;
  Object? _error;
  bool _introDone = false;

  @override
  void initState() {
    super.initState();
    AppState.load().then((s) {
      if (mounted) setState(() => _state = s);
    }, onError: (Object e) {
      if (mounted) setState(() => _error = e);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not start the app:\n$_error', textAlign: TextAlign.center),
          ),
        ),
      );
    }
    final state = _state;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      child: state == null
          ? const Scaffold(key: ValueKey('loading'), body: SizedBox.expand())
          : !_introDone
              ? SplashScreen(key: const ValueKey('intro'), onDone: () => setState(() => _introDone = true))
              : HomeScreen(key: const ValueKey('home'), state: state),
    );
  }
}
