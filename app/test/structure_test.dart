import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Repository layout from spec 8.4 (tests run from `app/`).
void main() {
  test('app directories and key files from spec 8.4 exist', () {
    const paths = [
      'lib/theme',
      'lib/tiles/soft_body.dart',
      'lib/tiles/icons.dart',
      'lib/features/dashboard',
      'lib/features/tile_detail',
      'lib/features/chat',
      'lib/features/settings',
      'lib/features/onboarding',
      'lib/data/local_db.dart',
      'lib/data/sync.dart',
      'lib/notifications/planner.dart',
      'lib/notifications/actions.dart',
      'lib/schedule/schedule.dart',
      'lib/l10n/app_pl.arb',
      'test/theme/tokens_contrast_test.dart',
      'test/schedule/schedule_test.dart',
      'test/notifications/planner_test.dart',
    ];
    final missing = [
      for (final p in paths)
        if (FileSystemEntity.typeSync(p) == FileSystemEntityType.notFound) p,
    ];
    expect(missing, isEmpty);
  });

  test('Android: reminders survive a reboot and an update, their buttons '
      'work with the app closed', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    for (final needed in [
      'android.permission.RECEIVE_BOOT_COMPLETED',
      'android.permission.SCHEDULE_EXACT_ALARM',
      'flutterlocalnotifications.ScheduledNotificationReceiver',
      'flutterlocalnotifications.ScheduledNotificationBootReceiver',
      'flutterlocalnotifications.ActionBroadcastReceiver',
      'android.intent.action.BOOT_COMPLETED',
      'android.intent.action.MY_PACKAGE_REPLACED',
    ]) {
      expect(manifest, contains(needed));
    }
    expect(
      File('lib/notifications/notification_service.dart').readAsStringSync(),
      contains(
        "@pragma('vm:entry-point')\n"
        'Future<void> notificationActionInBackground',
      ),
    );
  });

  test('supabase functions, shared modules and repo folders from 8.4', () {
    const functions = [
      'chat',
      'quick_add',
      'refresh_tiles',
      'daily_digest',
      'send_reminders',
      'maintenance',
      'account',
    ];
    const shared = [
      'llm_provider.ts',
      'tools.ts',
      'prompts.ts',
      'context.ts',
      'schedule.ts',
      'auth.ts',
    ];
    final paths = [
      for (final f in functions) '../supabase/functions/$f/index.ts',
      for (final s in shared) '../supabase/functions/_shared/$s',
      '../supabase/migrations',
      '../supabase/tests',
      '../evals',
      '../docs/spec.md',
      '../docs/decisions.md',
    ];
    final missing = [
      for (final p in paths)
        if (FileSystemEntity.typeSync(p) == FileSystemEntityType.notFound) p,
    ];
    expect(missing, isEmpty);
  });

  test('stricter analyzer rules stay on (no silently dropped futures, '
      'streams closed, no calls on dynamic)', () {
    final rules = File('analysis_options.yaml').readAsStringSync();
    for (final rule in [
      'unawaited_futures',
      'discarded_futures',
      'close_sinks',
      'cancel_subscriptions',
      'avoid_dynamic_calls',
      'unnecessary_parenthesis',
      'avoid_catches_without_on_clauses',
      'unnecessary_lambdas',
      'prefer_final_in_for_each',
      'no_literal_bool_comparisons',
      'only_throw_errors',
      'unnecessary_statements',
      'throw_in_finally',
      'avoid_slow_async_io',
      'test_types_in_equals',
      'literal_only_boolean_expressions',
      'no_adjacent_strings_in_list',
      'avoid_void_async',
      'prefer_asserts_in_initializer_lists',
      'use_string_buffers',
      'always_declare_return_types',
      'avoid_returning_null_for_void',
      'use_named_constants',
      'prefer_null_aware_method_calls',
      'deprecated_consistency',
      'avoid_positional_boolean_parameters',
      'use_enums',
      'unnecessary_breaks',
      'missing_whitespace_between_adjacent_strings',
      'avoid_type_to_string',
      'combinators_ordering',
      'no_self_assignments',
      'unnecessary_library_name',
      'use_super_parameters',
      'sort_unnamed_constructors_first',
      'unnecessary_raw_strings',
      'unnecessary_null_checks',
      'prefer_const_literals_to_create_immutables',
      'avoid_unused_constructor_parameters',
      'avoid_bool_literals_in_conditional_expressions',
      'use_colored_box',
      'use_decorated_box',
      'sized_box_shrink_expand',
      'noop_primitive_operations',
      'unnecessary_to_list_in_spreads',
      'tighten_type_of_initializing_formals',
      'unnecessary_late',
      'avoid_field_initializers_in_const_classes',
      'leading_newlines_in_multiline_strings',
      'no_runtimeType_toString',
      'avoid_escaping_inner_quotes',
      'avoid_redundant_argument_values',
      'directives_ordering',
      'unnecessary_null_aware_operator_on_extension_on_nullable',
      'unnecessary_nullable_for_final_variable_declarations',
      'avoid_final_parameters',
      'use_is_even_rather_than_modulo',
    ]) {
      expect(rules, contains('- $rule'), reason: rule);
    }
  });

  test('every config value is read from --dart-define (not dropped as a '
      'redundant default by the analyzer fix)', () {
    final config = File('lib/data/app_config.dart').readAsStringSync();
    for (final key in [
      'SUPABASE_URL',
      'SUPABASE_PUBLISHABLE_KEY',
      'GOOGLE_WEB_CLIENT_ID',
      'GOOGLE_IOS_CLIENT_ID',
      'PRIVACY_POLICY_URL',
    ]) {
      expect(config, contains("String.fromEnvironment('$key')"), reason: key);
    }
    expect(config, contains("bool.fromEnvironment('LOCAL_MODE')"));
  });

  test('calendar days are never counted as 24 h in lib/ (a clock change '
      'would skip or repeat a day): shiftDays / addDays instead', () {
    final offenders = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            f.readAsStringSync().contains('Duration(days'))
          f.path,
    ];
    expect(offenders, isEmpty);
  });
}
