import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the application layer stays platform and feature independent', () {
    final directory = Directory('lib/application');
    expect(directory.existsSync(), isTrue);

    final files = directory
        .listSync(recursive: true)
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
        'package:logic9/infrastructure/',
        'package:logic9/features/',
        'package:logic9/app/',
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
