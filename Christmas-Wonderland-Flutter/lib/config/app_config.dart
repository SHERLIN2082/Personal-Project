class AppConfig {
  /// The deployed API. To test against a local backend instead, pass e.g.
  /// `--dart-define=API_BASE_URL=http://10.0.2.2:3000` (Android emulator)
  /// or `http://localhost:3000` (Chrome / desktop).
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://personal-project-ten-nu.vercel.app/',
  );

  /// Google OAuth "Web application" client ID. It must be the same as the
  /// backend's GOOGLE_CLIENT_ID. Not a secret: Google sends it to every browser.
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '83436427086-7716v0gehanivdasj06uvvaue8kr3b84.apps.googleusercontent.com',
  );
}
