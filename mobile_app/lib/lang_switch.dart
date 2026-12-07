import 'package:flutter/material.dart';

import 'strings.dart';

/// EN / हिं / मरा buttons that change the language on the spot.
class LangSwitch extends StatelessWidget {
  final String current;
  final ValueChanged<String> onPick;
  const LangSwitch({super.key, required this.current, required this.onPick});

  static const _labels = {'en': 'EN', 'hi': 'हिं', 'mr': 'मरा'};

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: cs.outlineVariant)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final e in _labels.entries)
          Semantics(
            button: true,
            selected: current == e.key,
            label: Strings.languages[e.key],
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onPick(e.key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                decoration: BoxDecoration(
                    color: current == e.key ? cs.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(19)),
                child: Text(e.value,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: current == e.key ? cs.onPrimary : cs.outline)),
              ),
            ),
          ),
      ]),
    );
  }
}
