//! Smart Video Quality & Iran Network Adaptation Engine (Spec §10.1 & ADR-013/016).
//!
//! - Pre-connection benchmark selects initial profile (`Ultra`, `Balanced`, `LowLatency`)
//! - 2-minute periodic adaptive window tunes bitrate, FPS, and resolution smoothly
//! - 1-minute quality floor monitor ensures text remains crisp (never collapses below floor)
//! - Coordinates with 3-state P2P/Smart Relay mode (`ADR-013`) and Iran VPN bypass (`ADR-016`)

use std::time::Duration;

pub const ADAPTIVE_TUNING_INTERVAL: Duration = Duration::from_secs(120);
pub const QUALITY_FLOOR_INTERVAL: Duration = Duration::from_secs(60);

/// Legibility floor so Persian/English UI text never turns unreadable.
pub const MIN_LEGIBLE_BITRATE_KBPS: u32 = 450;
pub const MIN_LEGIBLE_FPS: u32 = 15;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum QualityTier {
    Ultra,
    Balanced,
    LowLatency,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum RelayPathMode {
    DirectP2P,
    IranRelayPrimary,
    IranRelayBackup,
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub struct NetworkSample {
    pub rtt_ms: u32,
    pub jitter_ms: u32,
    pub packet_loss_pct: f32,
    pub available_kbps: u32,
    pub relay_mode: RelayPathMode,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct QualityProfile {
    pub tier: QualityTier,
    pub target_bitrate_kbps: u32,
    pub target_fps: u32,
    pub scale_percent: u8,
    pub prefer_hw_codec: bool,
}

/// Pre-connection quick network benchmark -> initial profile (Spec §10.1).
pub fn benchmark_initial_profile(sample: NetworkSample) -> QualityProfile {
    if sample.rtt_ms <= 55 && sample.packet_loss_pct < 0.8 && sample.available_kbps >= 3500 {
        QualityProfile {
            tier: QualityTier::Ultra,
            target_bitrate_kbps: 3600,
            target_fps: 60,
            scale_percent: 100,
            prefer_hw_codec: true,
        }
    } else if sample.rtt_ms <= 140 && sample.packet_loss_pct < 2.5 && sample.available_kbps >= 1200 {
        QualityProfile {
            tier: QualityTier::Balanced,
            target_bitrate_kbps: 1800,
            target_fps: 30,
            scale_percent: 100,
            prefer_hw_codec: true,
        }
    } else {
        QualityProfile {
            tier: QualityTier::LowLatency,
            target_bitrate_kbps: 750,
            target_fps: 20,
            scale_percent: 85,
            prefer_hw_codec: true,
        }
    }
}

/// 2-minute periodic adaptive tuning step (smooth hysteresis, no rapid oscillation).
pub fn adapt_profile_2min(current: QualityProfile, sample: NetworkSample) -> QualityProfile {
    let mut next = current;
    let congested = sample.packet_loss_pct >= 2.5
        || sample.rtt_ms >= 180
        || sample.jitter_ms >= 45
        || sample.available_kbps < (current.target_bitrate_kbps * 3 / 4);

    let healthy = sample.packet_loss_pct < 0.5
        && sample.rtt_ms <= 75
        && sample.jitter_ms <= 18
        && sample.available_kbps >= (current.target_bitrate_kbps + 800);

    if congested {
        next.target_bitrate_kbps =
            ((current.target_bitrate_kbps as f32 * 0.78) as u32).max(MIN_LEGIBLE_BITRATE_KBPS);
        next.target_fps = current.target_fps.saturating_sub(10).max(MIN_LEGIBLE_FPS);
        next.tier = if next.target_bitrate_kbps <= 950 {
            QualityTier::LowLatency
        } else {
            QualityTier::Balanced
        };
    } else if healthy {
        let cap = if sample.relay_mode == RelayPathMode::DirectP2P {
            5000
        } else {
            3200
        };
        next.target_bitrate_kbps = ((current.target_bitrate_kbps as f32 * 1.22) as u32).min(cap);
        next.target_fps = (current.target_fps + 10).min(60);
        next.scale_percent = 100;
        next.tier = if next.target_bitrate_kbps >= 3000 {
            QualityTier::Ultra
        } else {
            QualityTier::Balanced
        };
    }
    enforce_quality_floor_1min(next)
}

/// 1-minute quality floor watchdog guaranteeing legible text and smooth cursor feedback.
pub fn enforce_quality_floor_1min(mut profile: QualityProfile) -> QualityProfile {
    if profile.target_bitrate_kbps < MIN_LEGIBLE_BITRATE_KBPS {
        profile.target_bitrate_kbps = MIN_LEGIBLE_BITRATE_KBPS;
    }
    if profile.target_fps < MIN_LEGIBLE_FPS {
        profile.target_fps = MIN_LEGIBLE_FPS;
    }
    if profile.scale_percent < 75 {
        profile.scale_percent = 75;
    }
    profile
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn benchmark_selects_expected_tiers() {
        let ultra = benchmark_initial_profile(NetworkSample {
            rtt_ms: 28,
            jitter_ms: 4,
            packet_loss_pct: 0.1,
            available_kbps: 8000,
            relay_mode: RelayPathMode::DirectP2P,
        });
        assert_eq!(ultra.tier, QualityTier::Ultra);
        assert_eq!(ultra.target_fps, 60);

        let low = benchmark_initial_profile(NetworkSample {
            rtt_ms: 260,
            jitter_ms: 60,
            packet_loss_pct: 4.0,
            available_kbps: 600,
            relay_mode: RelayPathMode::IranRelayPrimary,
        });
        assert_eq!(low.tier, QualityTier::LowLatency);
        assert!(low.target_bitrate_kbps >= MIN_LEGIBLE_BITRATE_KBPS);
    }

    #[test]
    fn adaptation_respects_floor_under_severe_congestion() {
        let mut p = benchmark_initial_profile(NetworkSample {
            rtt_ms: 90,
            jitter_ms: 15,
            packet_loss_pct: 1.0,
            available_kbps: 2000,
            relay_mode: RelayPathMode::IranRelayPrimary,
        });
        for _ in 0..8 {
            p = adapt_profile_2min(
                p,
                NetworkSample {
                    rtt_ms: 340,
                    jitter_ms: 85,
                    packet_loss_pct: 9.0,
                    available_kbps: 200,
                    relay_mode: RelayPathMode::IranRelayBackup,
                },
            );
        }
        assert_eq!(p.target_bitrate_kbps, MIN_LEGIBLE_BITRATE_KBPS);
        assert_eq!(p.target_fps, MIN_LEGIBLE_FPS);
    }
}
