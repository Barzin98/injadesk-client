/// Central feature flags for temporarily suspended capabilities (v2.1).
///
/// All underlying 3-word Persian phrase alias and short vanity numeric ID
/// infrastructure remains completely intact and dormant so flipping these flags
/// back to `true` re-enables them cleanly without rewriting code.
library injadesk_features;

class InjaFeatures {
  /// SUSPENDED_PHRASE_ALIAS: 3-word Persian phrase aliases are temporarily
  /// suspended in v2.1 to protect product IP during initial rollout.
  static const bool phraseAliasEnabled = bool.fromEnvironment(
    'INJADESK_PHRASE_ALIAS_ENABLED',
    defaultValue: false,
  );

  /// SUSPENDED_SHORT_VANITY: 5–7 digit short numeric vanity IDs are suspended
  /// so target validation strictly requires a full 10-digit Damm-valid ID.
  static const bool shortVanityNumericEnabled = bool.fromEnvironment(
    'INJADESK_SHORT_VANITY_ENABLED',
    defaultValue: false,
  );
}
