// Feature: Dependency rules
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('Given the package pubspec', () {
    late YamlMap pubspec;
    setUp(() {
      pubspec = loadYaml(File('pubspec.yaml').readAsStringSync()) as YamlMap;
    });

    test('When its runtime dependencies are read, '
        'Then they are only Flutter and Foundations', () {
      // Given
      final dependencies = pubspec['dependencies'] as YamlMap;
      // When
      final names = dependencies.keys.toSet();
      // Then
      expect(names, {'flutter', 'foundations'});
    });

    test('When the Foundations dependency is read, '
        'Then it is pinned to the v0.7.1 tag', () {
      // Given
      final dependencies = pubspec['dependencies'] as YamlMap;
      // When
      final git = (dependencies['foundations'] as YamlMap)['git'] as YamlMap;
      // Then
      expect(git['ref'], 'v0.7.1');
    });
  });

  group('Given every Dart file under lib/', () {
    final directive = RegExp(
      r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
      multiLine: true,
    );
    late Map<String, List<String>> urisByFile;
    setUp(() {
      urisByFile = {
        for (final file in Directory('lib').listSync(recursive: true))
          if (file is File && file.path.endsWith('.dart'))
            file.path: [
              for (final match in directive.allMatches(file.readAsStringSync()))
                match.group(1)!,
            ],
      };
    });

    test('When their imports and exports are read, '
        'Then none names Core, core_kit, or another micro app', () {
      // Given
      bool allowed(String uri) =>
          !uri.startsWith('package:') ||
          uri.startsWith('package:flutter/') ||
          uri.startsWith('package:foundations/') ||
          uri.startsWith('package:auth_microapp/');
      // When
      final offending = [
        for (final MapEntry(key: path, value: uris) in urisByFile.entries)
          for (final uri in uris)
            if (!allowed(uri)) '$path: $uri',
      ];
      // Then
      expect(urisByFile, isNotEmpty);
      expect(offending, isEmpty);
    });
  });
}
