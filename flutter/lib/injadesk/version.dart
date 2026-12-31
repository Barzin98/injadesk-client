/// Independent InjaDesk display version, OS binary version, edition flags,
/// and canonical endpoint constants shared across Windows, Android, macOS,
/// Linux, and iOS.
library injadesk_version;

const String kInjaDeskAppNameEn = 'inJaDesk';
const String kInjaDeskAppNameFa = 'اینجادسک';

/// User-facing unified Display Version (`1.0`, `1.1`, `2.0`, `2.1`, `2.2`, `2.3`, ...) — ADR-022.
const String kInjaDeskDisplayVersion = String.fromEnvironment(
  'INJADESK_DISPLAY_VERSION',
  defaultValue: '2.3',
);

/// 4-part OS binary FileVersion (`1.0.0.0`, `2.3.0.0`, ...) — Spec §2.1.
const String kInjaDeskBinaryVersion = String.fromEnvironment(
  'INJADESK_PE_VERSION',
  defaultValue: '2.3.0.0',
);

/// True when compiled as Portable (no-install, no-service, no-login, ephemeral ID).
const bool kInjaDeskIsPortable = bool.fromEnvironment(
  'INJADESK_PORTABLE',
  defaultValue: false,
);

const String kInjaDeskApiBaseUrl = String.fromEnvironment(
  'INJADESK_API_SERVER',
  defaultValue: 'https://api.injadesk.com',
);

const String kInjaDeskWebUrl = 'https://injadesk.com';
const String kInjaDeskPanelUrl = 'https://my.injadesk.com';
const String kInjaDeskSecurityUrl = 'https://injadesk.com/security';
const String kInjaDeskTermsUrl = 'https://injadesk.com/terms';
const String kInjaDeskPrivacyUrl = 'https://injadesk.com/privacy';
const String kInjaDeskDownloadUrl = 'https://injadesk.com/download';
