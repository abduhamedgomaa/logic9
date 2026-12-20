import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the sudoku domain stays independent of Flutter and isolates', () {
    final directory = Directory('lib/domain/sudoku');
    expect(directory.existsSync(), isTrue);

    final files = directory
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();
    expect(files, isNotEmpty);

    for (final file in files) {
      final source = file.readAsStringSync();
      for (final forbidden in const [
        'package:flutter/',
        'dart:isolate',
        'dart:io',
        'dart:ui',
        'package:logic9/application/',
        'package:logic9/infrastructure/',
        'package:logic9/features/',
      ]) {
        expect(
          source.contains(forbidden),
          isFalse,
          reason: '${file.path} must not depend on "$forbidden".',
        );
      }
    }
  });
}
