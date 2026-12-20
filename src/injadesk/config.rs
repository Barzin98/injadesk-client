//! Compile-time Iran infrastructure configuration injected via GitHub Actions Secrets.
//!
//! No production public key or hidden `.ir` backup endpoints are hardcoded in the
//! public AGPLv3 repository; CI injects them cleanly at build time.

pub const PRIMARY_ID_SERVER: &str = match option_env!("INJADESK_ID_SERVER") {
    Some(v) => v,
    None => "",
};

pub const BACKUP_ID_SERVER: &str = match option_env!("INJADESK_ID_SERVER_BACKUP") {
    Some(v) => v,
    None => "",
};

pub const PRIMARY_RELAY_SERVER: &str = match option_env!("INJADESK_RELAY_SERVER") {
    Some(v) => v,
    None => "",
};

pub const BACKUP_RELAY_SERVER: &str = match option_env!("INJADESK_RELAY_SERVER_BACKUP") {
    Some(v) => v,
    None => "",
};

pub const API_SERVER: &str = match option_env!("INJADESK_API_SERVER") {
    Some(v) if !v.is_empty() => v,
    _ => "https://api.injadesk.com",
};

pub const RS_PUB_KEY: &str = match option_env!("INJADESK_RS_PUB_KEY") {
    Some(v) => v,
    None => "",
};

/// Returns ordered ID server candidates (primary first, hidden backup failover second).
pub fn id_server_candidates() -> Vec<String> {
    let mut out = Vec::with_capacity(2);
    if !PRIMARY_ID_SERVER.trim().is_empty() {
        out.push(PRIMARY_ID_SERVER.trim().to_owned());
    }
    if !BACKUP_ID_SERVER.trim().is_empty() && BACKUP_ID_SERVER.trim() != PRIMARY_ID_SERVER.trim() {
        out.push(BACKUP_ID_SERVER.trim().to_owned());
    }
    out
}

/// Returns ordered Relay server candidates (primary first, hidden backup failover second).
pub fn relay_server_candidates() -> Vec<String> {
    let mut out = Vec::with_capacity(2);
    if !PRIMARY_RELAY_SERVER.trim().is_empty() {
        out.push(PRIMARY_RELAY_SERVER.trim().to_owned());
    }
    if !BACKUP_RELAY_SERVER.trim().is_empty()
        && BACKUP_RELAY_SERVER.trim() != PRIMARY_RELAY_SERVER.trim()
    {
        out.push(BACKUP_RELAY_SERVER.trim().to_owned());
    }
    out
}

/// Primary comma-joined rendezvous list for RustDesk's `custom-rendezvous-server` option.
pub fn primary_rendezvous_server() -> String {
    id_server_candidates().into_iter().next().unwrap_or_default()
}

/// Primary relay server host for RustDesk's `relay-server` option.
pub fn primary_relay_server() -> String {
    relay_server_candidates()
        .into_iter()
        .next()
        .unwrap_or_default()
}
