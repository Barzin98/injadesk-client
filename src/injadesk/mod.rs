//! InjaDesk Modular Overlay Layer (Cross-Platform Core)
//!
//! Keeps all InjaDesk-specific branding, Iran infrastructure injection,
//! 10-digit Damm checksum identity validation, readable remote password
//! generation, and privacy-by-default policies cleanly isolated from upstream
//! RustDesk 1.5.5 files for conflict-free monthly upstream syncs.

pub mod bootstrap;
pub mod config;
pub mod damm;
pub mod password;
pub mod quality;
pub mod security;
pub mod version;
