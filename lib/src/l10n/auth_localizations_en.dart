/// English texts of the auth micro app, by key.
abstract final class AuthLocalizationsEn {
  /// Texts by key. No text includes a username, a password, or a token.
  static const Map<String, String> texts = {
    'signIn.title': 'Sign in',
    'signIn.username.label': 'Username',
    'signIn.username.required': 'Enter your username.',
    'signIn.password.label': 'Password',
    'signIn.password.required': 'Enter your password.',
    'signIn.password.show': 'Show password',
    'signIn.password.hide': 'Hide password',
    'signIn.action': 'Sign in',
    'signIn.progress': 'Signing in…',
    'signIn.error.title': "Couldn't sign in",
    'signIn.error.invalidCredentials': 'The username or password is incorrect.',
    'signIn.error.accountLocked':
        'This account is locked. Contact support to unlock it.',
    'signIn.error.unreachable':
        "Can't reach the server. Check your connection and try again.",
    'signIn.error.general': 'Something went wrong. Try again.',
  };
}
