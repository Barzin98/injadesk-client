//! Startup bootstrap applied before RustDesk loads config/log directories.
//!
//! Overrides `hbb_common::config::APP_NAME` without modifying the upstream
//! `libs/hbb_common` git submodule, seeds compiled-in Iran server configuration,
//! and enforces InjaDesk's Privacy-by-Default media gates.

use hbb_common::config::{self, Config};
use std::sync::Once;

use super::{config as inja_cfg, password, version};

static INIT_ONCE: Once = Once::new();

/// Initializes InjaDesk runtime identity, Iran network defaults, and privacy gates.
pub fn init() {
    INIT_ONCE.call_once(|| {
        // 1. Isolate config/log/service paths under `inJaDesk` before Config reads disk.
        if let Ok(mut name) = config::APP_NAME.write() {
            *name = version::APP_NAME.to_owned();
        }

        // 2. Seed compiled-in Iran server/key defaults when unset or pointing at stock defaults.
        let id_server = inja_cfg::primary_rendezvous_server();
        if !id_server.is_empty() {
            let current = Config::get_option("custom-rendezvous-server");
            if current.is_empty() || current.contains("rustdesk.com") {
                Config::set_option("custom-rendezvous-server".to_owned(), id_server);
            }
        }

        let relay_server = inja_cfg::primary_relay_server();
        if !relay_server.is_empty() {
            let current = Config::get_option("relay-server");
            if current.is_empty() || current.contains("rustdesk.com") {
                Config::set_option("relay-server".to_owned(), relay_server);
            }
        }

        if !inja_cfg::RS_PUB_KEY.is_empty() {
            let current = Config::get_option("key");
            if current.is_empty() || current == config::RS_PUB_KEY {
                Config::set_option("key".to_owned(), inja_cfg::RS_PUB_KEY.to_owned());
            }
        }

        let current_api = Config::get_option("api-server");
        if current_api.is_empty() || current_api.contains("rustdesk.com") {
            Config::set_option("api-server".to_owned(), inja_cfg::API_SERVER.to_owned());
        }

        // 3. Enforce Privacy-by-Default (Spec §7.3):
        // Speaker, microphone, and webcam start disabled unless explicitly allowed as always-on.
        if Config::get_option("injadesk-always-allow-audio") != "Y" {
            Config::set_option("enable-audio".to_owned(), "N".to_owned());
        }
        if Config::get_option("injadesk-always-allow-mic") != "Y" {
            Config::set_option("injadesk-mic-enabled".to_owned(), "N".to_owned());
        }
        if Config::get_option("injadesk-always-allow-webcam") != "Y" {
            Config::set_option("injadesk-webcam-enabled".to_owned(), "N".to_owned());
        }
        // Global clipboard sync defaults to ON (Spec §9.2).
        if Config::get_option("enable-clipboard").is_empty() {
            Config::set_option("enable-clipboard".to_owned(), "Y".to_owned());
        }

        // 4. Seed readable 10-char temporary password (`HM128 - GR569`) into host engine.
        // Portable edition always rotates on launch; standard edition enforces format.
        if version::is_portable_edition() {
            super::security::rotate_readable_temporary_password();
        } else {
            super::security::ensure_readable_temporary_password();
        }
    });
}
