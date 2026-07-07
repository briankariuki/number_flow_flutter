// Auto-discovered by `flutter test`: wraps every test's main() so real-font
// goldens are deterministic. By default flutter_test renders with the "Ahem"
// font (every glyph a solid box), which can only validate layout/sizing/mask —
// not glyph shapes. Here we load a bundled, license-clean Roboto so goldens lock
// actual letterforms across machines (never the host system font).
//
// Non-golden tests are unaffected (loading a font is harmless).
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await _loadFont('Roboto', const [
    'test/fonts/Roboto-Regular.ttf',
    'test/fonts/Roboto-Bold.ttf',
  ]);
  await testMain();
}

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    final bytes = File(path).readAsBytes().then((b) => ByteData.view(b.buffer));
    loader.addFont(bytes);
  }
  await loader.load();
}
