import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'app_config.dart';
import 'on_device_db.dart';

/// Signed-in user, as much as the app needs.
class AuthUser {
  const AuthUser({required this.id, this.email});
  final String id;
  final String? email;
}

/// Sign-in methods (spec 8.1: e-mail, Google, Apple). Screens depend on
/// this interface so tests can use a fake.
abstract class AuthService {
  AuthUser? get currentUser;
  Stream<AuthUser?> get userChanges;

  /// Sends a 6-digit code to [email] (creates the account if needed).
  Future<void> sendEmailCode(String email);
  Future<void> verifyEmailCode(String email, String code);
  Future<void> signInWithGoogle();
  Future<void> signInWithApple();
  Future<void> signOut();
}

/// Supabase Auth implementation. Google and Apple use native sign-in and
/// pass the ID token to Supabase (`signInWithIdToken`).
class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this.config);

  final AppConfig config;
  bool _googleReady = false;

  sb.GoTrueClient get _auth => sb.Supabase.instance.client.auth;

  static AuthUser? _map(sb.User? u) =>
      u == null ? null : AuthUser(id: u.id, email: u.email);

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  @override
  Stream<AuthUser?> get userChanges =>
      _auth.onAuthStateChange.map((s) => _map(s.session?.user));

  @override
  Future<void> sendEmailCode(String email) =>
      _auth.signInWithOtp(email: email, shouldCreateUser: true);

  @override
  Future<void> verifyEmailCode(String email, String code) =>
      _auth.verifyOTP(type: sb.OtpType.email, email: email, token: code);

  @override
  Future<void> signInWithGoogle() async {
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize(
        clientId: config.googleIosClientId.isEmpty
            ? null
            : config.googleIosClientId,
        serverClientId: config.googleWebClientId,
      );
      _googleReady = true;
    }
    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) throw const AuthFailure('no Google id token');
    await _auth.signInWithIdToken(
      provider: sb.OAuthProvider.google,
      idToken: idToken,
    );
  }

  @override
  Future<void> signInWithApple() async {
    final rawNonce = _nonce();
    final credential = await SignInWithApple.getAppleIDCredential(
      scopes: [AppleIDAuthorizationScopes.email],
      nonce: sha256.convert(utf8.encode(rawNonce)).toString(),
    );
    final idToken = credential.identityToken;
    if (idToken == null) throw const AuthFailure('no Apple id token');
    await _auth.signInWithIdToken(
      provider: sb.OAuthProvider.apple,
      idToken: idToken,
      nonce: rawNonce,
    );
  }

  @override
  Future<void> signOut() => _auth.signOut();

  static String _nonce([int length = 32]) {
    const chars =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => chars[random.nextInt(chars.length)],
    ).join();
  }
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => 'AuthFailure: $message';
}

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);

/// True when the data lives only on this phone (`LOCAL_MODE`, no backend):
/// no account, no AI, no network.
final localModeProvider = Provider<bool>(
  (ref) => ref.watch(appConfigProvider).mode == AppMode.local,
);

/// Null without a backend (demo and local mode).
final authServiceProvider = Provider<AuthService?>((ref) {
  final config = ref.watch(appConfigProvider);
  return config.hasBackend ? SupabaseAuthService(config) : null;
});

/// Current user; starts with the restored session, then follows changes.
/// In local mode: the permanent user of this phone (no account).
final authUserProvider = StreamProvider<AuthUser?>((ref) async* {
  final auth = ref.watch(authServiceProvider);
  if (auth == null) {
    final id = await ref.watch(onDeviceUserProvider.future);
    yield id == null ? null : AuthUser(id: id);
    return;
  }
  yield auth.currentUser;
  yield* auth.userChanges;
});
