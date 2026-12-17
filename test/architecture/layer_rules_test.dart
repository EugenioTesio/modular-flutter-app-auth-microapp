// Feature: Layer rules
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The clean-architecture rules for one import or export.
abstract final class _LayerRules {
  static final RegExp _directive = RegExp(
    r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
    multiLine: true,
  );

  /// Returns the addresses [source] imports and exports.
  static List<String> urisOf(String source) => [
    for (final match in _directive.allMatches(source)) match.group(1)!,
  ];

  /// Whether the file at [path], relative to the package, may reach [uri].
  static bool allows(String path, String uri) {
    final target = _resolve(path, uri);
    final isMapper = path.startsWith('lib/src/domain/mappers/');
    if (path.startsWith('lib/src/domain/')) {
      return target.startsWith('lib/src/domain/') ||
          target.startsWith('lib/src/exceptions/') ||
          target.startsWith('package:foundations/') ||
          (target.startsWith('dart:') && target != 'dart:ui') ||
          (isMapper && target.startsWith('lib/src/data/models/'));
    }
    if (path.startsWith('lib/src/presentation/') &&
        target.startsWith('lib/src/data/')) {
      return false;
    }
    return !target.startsWith('package:') ||
        target.startsWith('package:flutter/') ||
        target.startsWith('package:foundations/');
  }

  /// Returns [uri] as a path under `lib/` when it names a file of this
  /// package, and unchanged otherwise.
  static String _resolve(String path, String uri) {
    const ownPackage = 'package:auth_microapp/';
    if (uri.startsWith(ownPackage)) {
      return 'lib/${uri.substring(ownPackage.length)}';
    }
    if (Uri.parse(uri).hasScheme) return uri;
    return Uri.parse('/$path').resolve(uri).path.substring(1);
  }
}

void main() {
  group('Given every Dart file under lib/src/', () {
    test('When their imports and exports are read, '
        'Then each one stays within its layer', () {
      // Given
      final files = [
        for (final file in Directory('lib/src').listSync(recursive: true))
          if (file is File && file.path.endsWith('.dart')) file,
      ];
      // When
      final offending = [
        for (final file in files)
          for (final uri in _LayerRules.urisOf(file.readAsStringSync()))
            if (!_LayerRules.allows(file.path, uri)) '${file.path}: $uri',
      ];
      // Then
      for (final layer in ['domain', 'data', 'presentation']) {
        expect(
          files.where((file) => file.path.startsWith('lib/src/$layer/')),
          isNotEmpty,
          reason: 'no files found in $layer/',
        );
      }
      expect(offending, isEmpty);
    });
  });

  group('Given the layer rules', () {
    const useCase = 'lib/src/domain/use_cases/sign_in.dart';
    const mapper = 'lib/src/domain/mappers/auth_user_mapper.dart';
    const screen = 'lib/src/presentation/sign_in/auth_sign_in_screen.dart';
    const repository = 'lib/src/data/repositories/auth_session_repository.dart';

    for (final (path, uri, allowed) in [
      (useCase, '../entities/auth_session.dart', true),
      (useCase, '../../exceptions/auth_exception.dart', true),
      (useCase, 'package:foundations/foundations.dart', true),
      (useCase, 'dart:async', true),
      (useCase, 'dart:ui', false),
      (useCase, '../../data/models/auth_user_model.dart', false),
      (
        useCase,
        'package:auth_microapp/src/data/models/auth_user_model.dart',
        false,
      ),
      (useCase, '../../presentation/session/publisher.dart', false),
      (useCase, '../../l10n/auth_localizations.dart', false),
      (useCase, 'package:flutter/widgets.dart', false),
      (useCase, 'package:http/http.dart', false),
      (mapper, '../../data/models/auth_user_model.dart', true),
      (mapper, '../../data/local/auth_session_local_store.dart', false),
      (screen, '../../domain/entities/auth_credentials.dart', true),
      (screen, '../../l10n/auth_localizations.dart', true),
      (screen, 'package:flutter/widgets.dart', true),
      (screen, '../../data/models/auth_user_model.dart', false),
      (repository, '../../domain/entities/auth_session.dart', true),
      (repository, 'package:core/core.dart', false),
      (repository, 'package:core_kit/core_kit.dart', false),
      (repository, 'package:accounts_microapp/accounts.dart', false),
    ]) {
      test('When $path reaches $uri, '
          'Then it is ${allowed ? 'allowed' : 'refused'}', () {
        // Given
        // When
        final result = _LayerRules.allows(path, uri);
        // Then
        expect(result, allowed);
      });
    }
  });
}
