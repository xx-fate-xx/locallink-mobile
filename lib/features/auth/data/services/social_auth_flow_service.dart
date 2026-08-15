import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart' hide AuthorizationRequest;

/// Result of a completed social OAuth flow.
///
/// Carries only what the backend needs — no access_token is included.
class SocialAuthCredentials {
  final String provider;
  final String code;

  /// Google PKCE verifier — required by the backend for token exchange.
  final String? codeVerifier;

  /// Google redirect URI — must match what was sent to the authorization server.
  final String? redirectUri;

  /// Apple raw nonce (pre-hash). Backend will re-hash and compare.
  final String? nonce;

  /// Apple full name — only present on the very first Sign-In authorization.
  final String? fullName;

  const SocialAuthCredentials({
    required this.provider,
    required this.code,
    this.codeVerifier,
    this.redirectUri,
    this.nonce,
    this.fullName,
  });
}

/// Handles the device-side OAuth flows for Google (via AppAuth) and Apple.
///
/// This class is responsible ONLY for driving the browser / native SDK flow
/// and returning the authorization code. Token exchange and validation happen
/// on the backend — never here.
class SocialAuthFlowService {
  final FlutterAppAuth _appAuth;

  SocialAuthFlowService({FlutterAppAuth? appAuth})
      : _appAuth = appAuth ?? const FlutterAppAuth();

  // ─── Google ──────────────────────────────────────────────────────────────

  /// Initiates the Google Sign-In flow.
  ///
  /// - Android: uses native Google Sign-In SDK (google_sign_in package).
  ///   Returns a serverAuthCode that the backend exchanges server-side.
  ///   Requires [serverClientId] = Web OAuth client ID so the backend can
  ///   exchange the code.
  ///
  /// - iOS: uses AppAuth authorization code + PKCE flow via browser.
  ///
  /// Throws [SocialAuthCancelledException] if the user cancels.
  /// Throws [SocialAuthException] on any other error.
  Future<SocialAuthCredentials> signInWithGoogle({
    required String clientId,
    required String redirectUri,
  }) async {
    if (Platform.isAndroid) {
      return _signInWithGoogleNative(serverClientId: clientId);
    }
    return _signInWithGoogleAppAuth(clientId: clientId, redirectUri: redirectUri);
  }

  /// Android: native Google Sign-In via google_sign_in package.
  Future<SocialAuthCredentials> _signInWithGoogleNative({
    required String serverClientId,
  }) async {
    final googleSignIn = GoogleSignIn(
      // serverClientId tells the SDK which Web client to generate the
      // serverAuthCode for — must be the Web OAuth client ID.
      serverClientId: serverClientId,
      scopes: ['openid', 'email', 'profile'],
    );

    try {
      // Sign out first so the account picker always shows.
      await googleSignIn.signOut();
      final account = await googleSignIn.signIn();

      if (account == null) {
        throw const SocialAuthCancelledException('Google Sign-In was cancelled.');
      }

      final serverAuthCode = account.serverAuthCode;
      if (serverAuthCode == null || serverAuthCode.isEmpty) {
        throw const SocialAuthException(
          'Google Sign-In did not return a server auth code. '
          'Make sure serverClientId is set to the Web OAuth client ID.',
        );
      }

      return SocialAuthCredentials(
        provider: 'google',
        code:     serverAuthCode,
        // Native Android serverAuthCode exchange does not use redirect_uri or PKCE.
        // Backend must omit redirect_uri from the token exchange request.
      );
    } on SocialAuthCancelledException {
      rethrow;
    } on SocialAuthException {
      rethrow;
    } catch (e) {
      final message = e.toString().toLowerCase();
      if (message.contains('cancel') || message.contains('sign_in_canceled')) {
        throw const SocialAuthCancelledException('Google Sign-In was cancelled.');
      }
      throw SocialAuthException('Google Sign-In failed: $e');
    }
  }

  /// iOS / other platforms: AppAuth authorization code + PKCE via browser.
  Future<SocialAuthCredentials> _signInWithGoogleAppAuth({
    required String clientId,
    required String redirectUri,
  }) async {
    try {
      final result = await _appAuth.authorize(
        AuthorizationRequest(
          clientId,
          redirectUri,
          serviceConfiguration: const AuthorizationServiceConfiguration(
            authorizationEndpoint:
                'https://accounts.google.com/o/oauth2/v2/auth',
            tokenEndpoint: 'https://oauth2.googleapis.com/token',
          ),
          scopes: ['openid', 'email', 'profile'],
          additionalParameters: {'access_type': 'offline'},
        ),
      );

      if (result.authorizationCode == null || result.codeVerifier == null) {
        throw const SocialAuthException(
          'Google Sign-In did not return an authorization code.',
        );
      }

      return SocialAuthCredentials(
        provider:     'google',
        code:         result.authorizationCode!,
        codeVerifier: result.codeVerifier!,
        redirectUri:  redirectUri,
      );
    } on SocialAuthCancelledException {
      rethrow;
    } on SocialAuthException {
      rethrow;
    } catch (e) {
      final message = e.toString().toLowerCase();
      if (message.contains('cancel') || message.contains('dismiss') ||
          message.contains('user_cancelled')) {
        throw const SocialAuthCancelledException('Google Sign-In was cancelled.');
      }
      throw SocialAuthException('Google Sign-In failed: $e');
    }
  }

  // ─── Apple ───────────────────────────────────────────────────────────────

  /// Initiates the Apple native Sign-In flow.
  ///
  /// On iOS, this shows the native Apple Sign-In sheet.
  /// On Android, it falls back to a web-based flow (requires backend endpoint).
  ///
  /// Note: `fullName` is only returned on the very first authorization.
  /// Apple will NOT return it on subsequent sign-ins — store it immediately.
  ///
  /// Throws [SocialAuthCancelledException] if the user cancels.
  /// Throws [SocialAuthException] on any other error.
  Future<SocialAuthCredentials> signInWithApple() async {
    // Generate a cryptographically random nonce.
    final rawNonce = _generateNonce();

    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: _sha256ofString(rawNonce), // Apple receives the hash
      );

      if (credential.authorizationCode.isEmpty) {
        throw const SocialAuthException(
          'Apple Sign-In did not return an authorization code.',
        );
      }

      // Compose display name from Apple's given/family name parts.
      final fullName = _buildFullName(
        credential.givenName,
        credential.familyName,
      );

      return SocialAuthCredentials(
        provider:  'apple',
        code:      credential.authorizationCode,
        nonce:     rawNonce, // send the RAW nonce; backend will re-hash
        fullName:  fullName,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        throw const SocialAuthCancelledException('Apple Sign-In was cancelled.');
      }
      throw SocialAuthException('Apple Sign-In failed: ${e.message}');
    } on SocialAuthCancelledException {
      rethrow;
    } on SocialAuthException {
      rethrow;
    } catch (e) {
      throw SocialAuthException('Apple Sign-In failed: $e');
    }
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────

  /// Generates a 32-byte cryptographically secure random nonce, base64url-encoded.
  String _generateNonce([int length = 32]) {
    final random = Random.secure();
    final bytes = List<int>.generate(length, (_) => random.nextInt(256));
    return base64Url.encode(bytes);
  }

  /// Returns the SHA-256 hex digest of [input].
  String _sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  String? _buildFullName(String? given, String? family) {
    final parts = [given, family].where((p) => p != null && p.isNotEmpty).toList();
    return parts.isEmpty ? null : parts.join(' ');
  }
}

// ─── Exceptions ──────────────────────────────────────────────────────────────

class SocialAuthException implements Exception {
  final String message;
  const SocialAuthException(this.message);

  @override
  String toString() => 'SocialAuthException: $message';
}

class SocialAuthCancelledException extends SocialAuthException {
  const SocialAuthCancelledException([super.message = 'Social sign-in was cancelled.']);
}

/// Thrown when the backend returns 404: the social identity is not linked to any account.
class SocialAccountNotFoundException implements Exception {
  final String provider;

  /// Display name returned by the social provider (may be null for Apple re-logins).
  final String? displayName;

  /// Email returned by the backend — used to pre-fill the registration form.
  final String? email;

  const SocialAccountNotFoundException(this.provider, {this.displayName, this.email});

  @override
  String toString() => 'SocialAccountNotFoundException: no account linked to $provider';
}
