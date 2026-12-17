import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../exceptions/auth_exception.dart';
import 'auth_localizations_en.dart';

/// Texts of the auth micro app's screens and messages.
///
/// Use this to read a text in a widget: `AuthLocalizations.of(context)`.
///
/// Built-in: the auth micro app lists [delegate] among its localizations
/// delegates, so Core loads it with the app's locale. Only English is
/// supported, and [of] falls back to English when nothing was loaded.
@immutable
final class AuthLocalizations {
  const AuthLocalizations._(this._texts);

  /// Delegate that loads the texts for a supported locale.
  static const LocalizationsDelegate<AuthLocalizations> delegate =
      _AuthLocalizationsDelegate();

  final Map<String, String> _texts;

  /// Returns the texts loaded for [context], or the English ones when none
  /// were loaded.
  ///
  /// Parameters:
  /// * [context] - A context below the app's localizations.
  static AuthLocalizations of(BuildContext context) =>
      Localizations.of<AuthLocalizations>(context, AuthLocalizations) ??
      const AuthLocalizations._(AuthLocalizationsEn.texts);

  String _text(String key) => _texts[key] ?? AuthLocalizationsEn.texts[key]!;

  /// Title of the sign-in screen.
  String get signInTitle => _text('signIn.title');

  /// Label of the username field.
  String get usernameLabel => _text('signIn.username.label');

  /// Message shown when the username is empty.
  String get usernameRequired => _text('signIn.username.required');

  /// Label of the password field.
  String get passwordLabel => _text('signIn.password.label');

  /// Message shown when the password is empty.
  String get passwordRequired => _text('signIn.password.required');

  /// Label of the control that shows the password.
  String get passwordShow => _text('signIn.password.show');

  /// Label of the control that hides the password.
  String get passwordHide => _text('signIn.password.hide');

  /// Label of the sign-in action.
  String get signInAction => _text('signIn.action');

  /// Text announced while a sign-in is in progress.
  String get signInProgress => _text('signIn.progress');

  /// Title of the message shown when a sign-in didn't succeed.
  String get errorTitle => _text('signIn.error.title');

  /// Message shown when the username or password is incorrect.
  String get errorInvalidCredentials =>
      _text('signIn.error.invalidCredentials');

  /// Message shown when the account is locked.
  String get errorAccountLocked => _text('signIn.error.accountLocked');

  /// Message shown when the backend can't be reached.
  String get errorUnreachable => _text('signIn.error.unreachable');

  /// Message shown for any other outcome.
  String get errorGeneral => _text('signIn.error.general');

  /// Returns the message for a sign-in that didn't succeed.
  ///
  /// Parameters:
  /// * [type] - The exception type of the attempt.
  ///
  /// Returns [errorInvalidCredentials], [errorAccountLocked], or
  /// [errorUnreachable] for those types, and [errorGeneral] for any other.
  String signInError(AuthExceptionType type) => switch (type) {
    AuthExceptionType.invalidCredentials => errorInvalidCredentials,
    AuthExceptionType.accountLocked => errorAccountLocked,
    AuthExceptionType.unreachable => errorUnreachable,
    AuthExceptionType.tokenRejected ||
    AuthExceptionType.backendError => errorGeneral,
  };
}

final class _AuthLocalizationsDelegate
    extends LocalizationsDelegate<AuthLocalizations> {
  const _AuthLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'en';

  @override
  Future<AuthLocalizations> load(Locale locale) =>
      SynchronousFuture(const AuthLocalizations._(AuthLocalizationsEn.texts));

  @override
  bool shouldReload(_AuthLocalizationsDelegate old) => false;
}
