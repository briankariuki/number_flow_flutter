// A clean, self-running showcase used to record the README header gif.
//
// Run it directly (use --release so the animation is smooth for recording):
//   flutter run -d macos --release -t lib/showcase.dart
//
// It cycles through a handful of scenes on a timer (no controls), sized and
// styled for a header capture. Screen-record the window, then convert with
// ffmpeg (see tool/make_header_gif.sh).
//
// Smoothness notes:
// - One NumberFlow instance drives every scene, so each change (value AND
//   format) reconciles into a digit roll — the star of the show — instead of a
//   widget swap.
// - The label sits in its own cross-fade widget so it never rebuilds (or
//   competes with) the number's subtree.
// - Record in --release; debug mode is janky.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:number_flow_flutter/number_flow_flutter.dart';

// Palette: #f72585 #7209b7 #3a0ca3 #4361ee #4cc9f0
const _magenta = Color(0xFFF72585);
const _purple = Color(0xFF7209B7);
const _indigo = Color(0xFF3A0CA3);
const _blue = Color(0xFF4361EE);
const _sky = Color(0xFF4CC9F0);

// Number/label text is restricted to white, black, or dark blue (indigo).
const _white = Color(0xFFFFFFFF);
const _black = Color(0xFF000000);

void main() => runApp(const ShowcaseApp());

class ShowcaseApp extends StatelessWidget {
  const ShowcaseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(debugShowCheckedModeBanner: false, home: ShowcasePage());
  }
}

/// One frame of the loop: a value, how to format it, and its colour theme.
class _Scene {
  const _Scene({required this.label, required this.value, required this.bg, required this.fg, required this.accent, this.format});

  final String label;
  final num value;
  final NumberFlowFormat? format;

  /// Scene background, number colour, and label (accent) colour.
  final Color bg;
  final Color fg;
  final Color accent;
}

class ShowcasePage extends StatefulWidget {
  const ShowcasePage({super.key});

  @override
  State<ShowcasePage> createState() => _ShowcasePageState();
}

class _ShowcasePageState extends State<ShowcasePage> {
  // Every scene has its OWN background from the 5-colour palette. The number is
  // white / black / dark-blue only — whichever contrasts best with that bg
  // (computed, all ≥ WCAG AA). The label reuses the number colour so it's always
  // legible too.
  static const _scenes = <_Scene>[
    // Counter — magenta bg, black number (5.56:1).
    _Scene(label: 'Counter', value: 1234, bg: _magenta, fg: _black, accent: _black),
    _Scene(label: 'Counter', value: 84210, bg: _magenta, fg: _white, accent: _white),
    // Currency — purple bg, white number (8.61:1).
    _Scene(
      label: 'Currency',
      value: 1059.57,
      format: NumberFlowFormat.currency(currencyCode: 'USD', symbol: r'$'),
      bg: _purple,
      fg: _white,
      accent: _white,
    ),
    _Scene(
      label: 'Currency',
      value: 92.40,
      format: NumberFlowFormat.currency(currencyCode: 'USD', symbol: r'$'),
      bg: _purple,
      fg: _white,
      accent: _white,
    ),
    // Percent — blue bg, white number (5.02:1).
    _Scene(label: 'Percent', value: 0.128, format: NumberFlowFormat.percent(), bg: _blue, fg: _white, accent: _white),
    _Scene(label: 'Percent', value: 0.947, format: NumberFlowFormat.percent(), bg: _blue, fg: _white, accent: _white),
    // Compact — indigo bg, white number (11.92:1).
    _Scene(label: 'Compact', value: 1240000, format: NumberFlowFormat.compact(maxFraction: 1), bg: _indigo, fg: _white, accent: _white),
    // Scientific — sky bg, dark-blue number (6.20:1).
    _Scene(label: 'Scientific', value: 60221, format: NumberFlowFormat.scientific(maxFraction: 2), bg: _sky, fg: _indigo, accent: _indigo),
  ];

  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 2800), (_) {
      setState(() => _i = (_i + 1) % _scenes.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scenes[_i];
    // The background fades between scenes via AnimatedContainer; this does not
    // rebuild the NumberFlow into a jump — the digits still roll underneath.
    // A Material ancestor supplies a default text style (no stray underline).
    return Material(
      color: Colors.transparent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
        color: scene.bg,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Kicker(text: scene.label, color: scene.accent),
            const SizedBox(height: 16),
            // Fixed height so the number never shifts vertically between scenes
            // (mask/line-height can vary slightly by format). Centred within.
            SizedBox(
              height: 200,
              child: Center(
                // A single NumberFlow instance across all scenes (no key, no
                // AnimatedSwitcher) so every scene change — including a format
                // change — reconciles and ROLLS the digits rather than swapping
                // the widget out.
                child: NumberFlow(
                  value: scene.value,
                  format: scene.format,
                  locale: 'en_US',
                  spring: NumberFlowSpring.ios,
                  style: TextStyle(fontSize: 128, fontWeight: FontWeight.w800, color: scene.fg, letterSpacing: -2, decoration: TextDecoration.none),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The small brand label above the number, cross-fading on change. Isolated in
/// its own widget so it never rebuilds the number's subtree.
class _Kicker extends StatelessWidget {
  const _Kicker({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: Text(
        text.toUpperCase(),
        key: ValueKey(text),
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: 3, color: color, decoration: TextDecoration.none),
      ),
    );
  }
}
