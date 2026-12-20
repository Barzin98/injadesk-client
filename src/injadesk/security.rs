//! Multi-layer InjaDesk Security Engine (Spec §5 & Sub-Phase 4.4):
//! - Injects CSPRNG readable 10-char temporary passwords (`HM128 - GR569`) directly
//!   into `hbb_common::password_security::TEMPORARY_PASSWORD` without patching submodule.
//! - Tightens host anti-brute-force auto-rotation to 4 consecutive wrong attempts with
//!   progressive exponential backoff (1s -> 2s -> 4s -> 8s).
//! - Provides non-blocking server target-spraying verification telemetry hook.

use std::time::Duration;

/// Maximum wrong temporary-password attempts before forcing instant rotation (Spec §5.2: 3–5).
pub const MAX_TEMP_PASSWORD_FAILURES: i32 = 4;

/// Computes progressive exponential backoff delay for consecutive failed password attempts.
/// Attempt 1 -> 1s, Attempt 2 -> 2s, Attempt 3 -> 4s, Attempt 4+ -> 8s.
#[inline]
pub fn failure_backoff_duration(consecutive_failures: i32) -> Duration {
    if consecutive_failures <= 0 {
        return Duration::from_secs(0);
    }
    let exp = (consecutive_failures - 1).min(3) as u32;
    Duration::from_secs(1u64 << exp)
}

/// Rotates the active host temporary password to a fresh unambiguous `HM128 - GR569` value.
pub fn rotate_readable_temporary_password() -> String {
    let pw = super::password::generate_remote_password();
    if let Ok(mut guard) = hbb_common::password_security::TEMPORARY_PASSWORD.write() {
        *guard = pw.clone();
    }
    hbb_common::config::Config::set_option("injadesk-ephemeral-password".to_owned(), pw.clone());
    pw
}

/// Ensures the active host temporary password uses InjaDesk's readable `HM128 - GR569` format.
pub fn ensure_readable_temporary_password() -> String {
    let current = hbb_common::password_security::temporary_password();
    if super::password::is_valid_remote_password_format(&current) {
        return current;
    }
    rotate_readable_temporary_password()
}

/// Asynchronous best-effort notification to `POST /api/v1/identity/verify-attempt`
/// so distributed credential-stuffing / target-spraying is blocked atomically in Redis.
pub fn report_auth_attempt_async(target_id: String, success: bool, source_ip: String) {
    let api_base = super::config::API_SERVER.trim_end_matches('/').to_owned();
    if api_base.is_empty() || target_id.is_empty() {
        return;
    }
    std::thread::spawn(move || {
        let url = format!("{}/api/v1/identity/verify-attempt", api_base);
        let payload = serde_json::json!({
            "target_id": target_id,
            "success": success,
            "source_ip": source_ip,
        });
        let client = reqwest::blocking::Client::builder()
            .timeout(Duration::from_secs(3))
            .build();
        if let Ok(client) = client {
            let _ = client.post(&url).json(&payload).send();
        }
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn exponential_backoff_scales_and_caps_cleanly() {
        assert_eq!(failure_backoff_duration(0), Duration::from_secs(0));
        assert_eq!(failure_backoff_duration(1), Duration::from_secs(1));
        assert_eq!(failure_backoff_duration(2), Duration::from_secs(2));
        assert_eq!(failure_backoff_duration(3), Duration::from_secs(4));
        assert_eq!(failure_backoff_duration(4), Duration::from_secs(8));
        assert_eq!(failure_backoff_duration(10), Duration::from_secs(8));
    }
}
