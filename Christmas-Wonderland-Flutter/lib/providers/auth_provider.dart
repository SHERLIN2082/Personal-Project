import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../config/app_config.dart';
import '../models/participant.dart';
import '../services/api_client.dart';
import '../services/secure_storage_service.dart';

/// `restoring`: reading a saved session at boot; `loading`: a sign-in in flight.
enum AuthStatus { restoring, loading, unauthenticated, authenticated }

class AuthState {
  final AuthStatus status;
  final Participant? user;
  final String? errorMessage;

  const AuthState({
    required this.status,
    this.user,
    this.errorMessage,
  });

  const AuthState.loading() : this(status: AuthStatus.loading);
  const AuthState.unauthenticated({String? errorMessage})
      : this(status: AuthStatus.unauthenticated, errorMessage: errorMessage);
  const AuthState.authenticated(Participant user)
      : this(status: AuthStatus.authenticated, user: user);
}

final secureStorageProvider = Provider<SecureStorageService>(
  (ref) => SecureStorageService(),
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return ApiClient(storage: storage);
});

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(
    storage: ref.watch(secureStorageProvider),
    apiClient: ref.watch(apiClientProvider),
  );
});

class AuthNotifier extends StateNotifier<AuthState> {
  final SecureStorageService _storage;
  final ApiClient _apiClient;
  final GoogleSignIn _googleSignIn;

  AuthNotifier({
    required SecureStorageService storage,
    required ApiClient apiClient,
    GoogleSignIn? googleSignIn,
  })  : _storage = storage,
        _apiClient = apiClient,
        _googleSignIn = googleSignIn ??
            GoogleSignIn(
              scopes: ['email', 'profile'],
              clientId: kIsWeb && AppConfig.googleWebClientId.isNotEmpty
                  ? AppConfig.googleWebClientId
                  : null,
              serverClientId: !kIsWeb && AppConfig.googleWebClientId.isNotEmpty
                  ? AppConfig.googleWebClientId
                  : null,
            ),
        super(const AuthState(status: AuthStatus.restoring)) {
    _apiClient.onSessionExpired = handleSessionExpired;
    if (kIsWeb) {
      _googleSignIn.onCurrentUserChanged.listen((account) async {
        if (account != null && state.status != AuthStatus.authenticated) {
          final auth = await account.authentication;
          final idToken = auth.idToken;
          if (idToken != null && idToken.isNotEmpty) {
            try {
              final result = await _apiClient.loginWithGoogle(idToken);
              await _storage.saveSession(result.accessToken, result.user);
              state = AuthState.authenticated(result.user);
            } on AuthForbiddenException catch (e) {
              await _googleSignIn.signOut();
              state = AuthState.unauthenticated(errorMessage: e.message);
            } catch (_) {
              state = const AuthState.unauthenticated(
                errorMessage: 'Sign-in failed. Please try again.',
              );
            }
          }
        }
      });
    }
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final token = await _storage.getToken();
    final user = await _storage.getUser();
    if (token != null && token.isNotEmpty && user != null) {
      state = AuthState.authenticated(user);
    } else {
      state = const AuthState.unauthenticated();
    }
  }

  Future<void> signInWithGoogle() async {
    state = const AuthState.loading();
    try {
      await _googleSignIn.signOut();
      final account = await _googleSignIn.signIn();
      if (account == null) {
        state = const AuthState.unauthenticated();
        return;
      }

      final auth = await account.authentication;
      final idToken = auth.idToken;
      if (idToken == null || idToken.isEmpty) {
        state = const AuthState.unauthenticated(
          errorMessage: 'Could not retrieve Google ID token. Please try again.',
        );
        return;
      }

      final result = await _apiClient.loginWithGoogle(idToken);
      await _storage.saveSession(result.accessToken, result.user);
      state = AuthState.authenticated(result.user);
    } on AuthForbiddenException catch (e) {
      await _googleSignIn.signOut();
      state = AuthState.unauthenticated(errorMessage: e.message);
    } on NetworkException catch (e) {
      state = AuthState.unauthenticated(errorMessage: e.message);
    } on PlatformException catch (e) {
      // Google's own failure (e.g. "ApiException: 10" = the app's package
      // name / SHA-1 isn't registered as an Android OAuth client).
      debugPrint('Google sign-in failed: ${e.code} ${e.message}');
      state = AuthState.unauthenticated(
        errorMessage: 'Google sign-in failed (${e.code}: ${e.message}).',
      );
    } catch (e) {
      debugPrint('Sign-in failed: $e');
      state = const AuthState.unauthenticated(
        errorMessage: 'Sign-in failed. Please try again.',
      );
    }
  }

  Future<void> logout() async {
    await _storage.clearSession();
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    state = const AuthState.unauthenticated();
  }

  /// Keeps the cached user (name/role) in sync after the server tells us more.
  Future<void> refreshUser(Participant user) async {
    final token = await _storage.getToken();
    if (token == null) return;
    await _storage.saveSession(token, user);
    if (state.status == AuthStatus.authenticated) state = AuthState.authenticated(user);
  }

  void handleSessionExpired() {
    state = const AuthState.unauthenticated(
      errorMessage: 'Your session expired. Please sign in again.',
    );
  }
}
