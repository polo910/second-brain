// The analyzer sees `String.fromEnvironment` as '' (the default) and would
// drop the arguments, which would break `--dart-define` configuration.
// ignore_for_file: avoid_redundant_argument_values

/// Build-time configuration, passed with
/// `flutter run --dart-define-from-file=../.env` (see `.env.example`).
/// Only the publishable Supabase key belongs here, never a secret key.
class AppConfig {
  const AppConfig({
    required this.supabaseUrl,
    required this.publishableKey,
    this.googleWebClientId = '',
    this.googleIosClientId = '',
    this.privacyPolicyUrl = '',
  });

  factory AppConfig.fromEnvironment() => const AppConfig(
    supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
    publishableKey: String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
    googleWebClientId: String.fromEnvironment('GOOGLE_WEB_CLIENT_ID'),
    googleIosClientId: String.fromEnvironment('GOOGLE_IOS_CLIENT_ID'),
    privacyPolicyUrl: String.fromEnvironment('PRIVACY_POLICY_URL'),
  );

  final String supabaseUrl;

  /// `sb_publishable_…` (spec 8.1).
  final String publishableKey;

  /// OAuth client ids for native Google sign-in (the web id is the
  /// "server client id" Supabase verifies the token against).
  final String googleWebClientId;
  final String googleIosClientId;

  /// Link shown in Settings (spec 12); hidden while empty.
  final String privacyPolicyUrl;

  /// Without a backend the app runs in local demo mode.
  bool get hasBackend => supabaseUrl.isNotEmpty && publishableKey.isNotEmpty;

  bool get hasGoogle => googleWebClientId.isNotEmpty;

  /// Refuses secret keys by mistake put into the app config.
  bool get keyLooksPublishable =>
      publishableKey.isEmpty || publishableKey.startsWith('sb_publishable_');
}
