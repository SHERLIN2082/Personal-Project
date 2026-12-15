class AppConfig {
  /// The deployed API. To test against a local backend instead, pass e.g.
  /// `--dart-define=API_BASE_URL=http://localhost:3000`.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://personal-project-three-ecru.vercel.app',
  );

  /// Google OAuth "Web application" client ID. It must be the same as the
  /// backend's GOOGLE_CLIENT_ID. Not a secret: Google sends it to every browser.
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '83436427086-ebjpi3596j7853ot1o52pg3dvj1fk32h.apps.googleusercontent.com',
  );
}
