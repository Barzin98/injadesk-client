//! Independent InjaDesk branding, path, and dual versioning constants.
//!
//! Separates the simple user-facing Display Version (`1`, `1.1`, `2`, ...)
//! from the 4-part OS PE FileVersion (`1.0.0.0`, `1.1.0.0`, ...) required
//! by Windows binaries and MSIX packages (ADR-021 / INJADESK-SPEC-V1 §2.1).

pub const APP_NAME: &str = "inJaDesk";
pub const SERVICE_NAME: &str = "InjaDeskService";
pub const SERVICE_DESCRIPTION: &str = "inJaDesk High-Security Remote Desktop Engine - Maintains encrypted P2P & relay unattended access, hardware-accelerated display capture, and zero-trust session protection. (https://injadesk.com)";
pub const CLIPBOARD_OWNER_FORMAT: &str = "INJADESK_CLIPBOARD_OWNER_FORMAT";
pub const WINDOWS_INSTALL_DIR: &str = r"C:\Program Files\inJaDesk";

/// Unified cross-platform Display Version (e.g. "1.0", "2.1" — ADR-022).
pub const DISPLAY_VERSION: &str = match option_env!("INJADESK_DISPLAY_VERSION") {
    Some(v) if !v.is_empty() => v,
    _ => "2.1",
};

/// Four-part binary version for Windows PE metadata / OS comparisons (e.g. "2.1.0.0").
pub const BINARY_VERSION: &str = match option_env!("INJADESK_PE_VERSION") {
    Some(v) if !v.is_empty() => v,
    _ => "2.1.0.0",
};

/// SUSPENDED_PHRASE_ALIAS: Mirrors `InjaFeatures.phraseAliasEnabled` in Dart.
pub const PHRASE_ALIAS_ENABLED: bool = false;

/// True when compiled as the Portable (no-install, no-service, no-login, ephemeral ID) edition.
#[inline]
pub const fn is_portable_edition() -> bool {
    if cfg!(feature = "injadesk_portable") {
        return true;
    }
    match option_env!("INJADESK_PORTABLE") {
        Some(v) => matches!(v.as_bytes(), b"1" | b"true" | b"TRUE" | b"yes"),
        None => false,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn display_and_binary_versions_are_non_empty() {
        assert_eq!(APP_NAME, "inJaDesk");
        assert!(!DISPLAY_VERSION.is_empty());
        assert_eq!(BINARY_VERSION.split('.').count(), 4);
    }
}
