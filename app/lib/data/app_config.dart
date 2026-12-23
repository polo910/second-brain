// The analyzer sees `String.fromEnvironment` as '' (the default) and would
// drop the arguments, which would break `--dart-define` configuration.
// ignore_for_file: avoid_redundant_argument_values

/// Where the data lives, decided in one place ([AppConfig.mode]).
enum AppMode {
  /// Account and sync: SUPABASE_URL and the key are set (always wins).
  supabase,

  /// No server, `LOCAL_MODE=true`: real data kept only on this phone.
  local,

  /// No server and no flag: sample data, nothing is saved.
  demo,
}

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
    this.localMode = false,
  });

  factory AppConfig.fromEnvironment() => const AppConfig(
    supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
    publishableKey: String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
    googleWebClientId: String.fromEnvironment('GOOGLE_WEB_CLIENT_ID'),
    googleIosClientId: String.fromEnvironment('GOOGLE_IOS_CLIENT_ID'),
    privacyPolicyUrl: String.fromEnvironment('PRIVACY_POLICY_URL'),
    localMode: bool.fromEnvironment('LOCAL_MODE'),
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

  /// `--dart-define=LOCAL_MODE=true`; ignored when there is a backend.
  final bool localMode;

  AppMode get mode => hasBackend
      ? AppMode.supabase
      : localMode
      ? AppMode.local
      : AppMode.demo;

  bool get hasBackend => supabaseUrl.isNotEmpty && publishableKey.isNotEmpty;

  bool get hasGoogle => googleWebClientId.isNotEmpty;

  /// Refuses secret keys by mistake put into the app config.
  bool get keyLooksPublishable =>
      publishableKey.isEmpty || publishableKey.startsWith('sb_publishable_');
}
