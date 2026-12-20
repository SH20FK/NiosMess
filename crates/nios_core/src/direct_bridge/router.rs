//! One-shot Direct Bridge route selector (NO QUIC handover in v1).
//! Cascade: `LAN mDNS (800 ms) -> Iroh Direct P2P (2 500 ms) -> nios_sdk E2EE Relay fallback`.

pub const LAN_TIMEOUT_MS: u64 = 800;
pub const DIRECT_TIMEOUT_MS: u64 = 2500;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BridgeRoute {
    Lan,
    Direct,
    RelayFallback,
}

impl BridgeRoute {
    pub const fn as_str(self) -> &'static str {
        match self {
            Self::Lan => "lan",
            Self::Direct => "direct",
            Self::RelayFallback => "relay_fallback",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BridgeFallbackReason {
    None,
    LanTimeout,
    LanPermissionDenied,
    ApIsolation,
    DirectTimeout,
    FirewallBlocked,
    WebPlatform,
    PeerOffline,
}

impl BridgeFallbackReason {
    pub const fn as_str(self) -> &'static str {
        match self {
            Self::None => "none",
            Self::LanTimeout => "lan_timeout",
            Self::LanPermissionDenied => "lan_permission_denied",
            Self::ApIsolation => "ap_isolation",
            Self::DirectTimeout => "direct_timeout",
            Self::FirewallBlocked => "firewall_blocked",
            Self::WebPlatform => "web_platform",
            Self::PeerOffline => "peer_offline",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RouteDecision {
    pub route: BridgeRoute,
    pub fallback_reason: BridgeFallbackReason,
    pub elapsed_ms: u64,
}

/// Selects the transfer route exactly once at transfer start.
pub async fn select_route(
    lan_probe_addr: Option<String>,
    direct_probe_addr: Option<String>,
    nearby_wifi_granted: bool,
    peer_online: bool,
) -> RouteDecision {
    #[cfg(target_arch = "wasm32")]
    {
        let _ = (lan_probe_addr, direct_probe_addr, nearby_wifi_granted, peer_online);
        RouteDecision {
            route: BridgeRoute::RelayFallback,
            fallback_reason: BridgeFallbackReason::WebPlatform,
            elapsed_ms: 0,
        }
    }

    #[cfg(not(target_arch = "wasm32"))]
    {
        use std::time::{Duration, Instant};

        let started = Instant::now();
        if !peer_online {
            return RouteDecision {
                route: BridgeRoute::RelayFallback,
                fallback_reason: BridgeFallbackReason::PeerOffline,
                elapsed_ms: started.elapsed().as_millis() as u64,
            };
        }

        let lan_reason = if !nearby_wifi_granted {
            BridgeFallbackReason::LanPermissionDenied
        } else if let Some(addr) = lan_probe_addr.as_deref().filter(|s| !s.trim().is_empty()) {
            let ok = tokio::time::timeout(
                Duration::from_millis(LAN_TIMEOUT_MS),
                tokio::net::TcpStream::connect(addr.trim()),
            )
            .await;
            if matches!(ok, Ok(Ok(_))) {
                return RouteDecision {
                    route: BridgeRoute::Lan,
                    fallback_reason: BridgeFallbackReason::None,
                    elapsed_ms: started.elapsed().as_millis() as u64,
                };
            }
            match ok {
                Err(_) => BridgeFallbackReason::LanTimeout,
                Ok(Err(_)) => BridgeFallbackReason::ApIsolation,
                Ok(Ok(_)) => unreachable!(),
            }
        } else {
            BridgeFallbackReason::ApIsolation
        };

        if let Some(addr) = direct_probe_addr.as_deref().filter(|s| !s.trim().is_empty()) {
            let ok = tokio::time::timeout(
                Duration::from_millis(DIRECT_TIMEOUT_MS),
                tokio::net::TcpStream::connect(addr.trim()),
            )
            .await;
            if matches!(ok, Ok(Ok(_))) {
                return RouteDecision {
                    route: BridgeRoute::Direct,
                    fallback_reason: lan_reason,
                    elapsed_ms: started.elapsed().as_millis() as u64,
                };
            }
            let direct_reason = match ok {
                Err(_) => BridgeFallbackReason::DirectTimeout,
                Ok(Err(_)) => BridgeFallbackReason::FirewallBlocked,
                Ok(Ok(_)) => unreachable!(),
            };
            return RouteDecision {
                route: BridgeRoute::RelayFallback,
                fallback_reason: direct_reason,
                elapsed_ms: started.elapsed().as_millis() as u64,
            };
        }

        RouteDecision {
            route: BridgeRoute::RelayFallback,
            fallback_reason: lan_reason,
            elapsed_ms: started.elapsed().as_millis() as u64,
        }
    }
}

#[cfg(all(test, not(target_arch = "wasm32")))]
mod tests {
    use super::*;
    use tokio::net::TcpListener;

    #[tokio::test]
    async fn selects_lan_when_local_listener_reachable() {
        let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
        let addr = listener.local_addr().unwrap().to_string();
        let decision = select_route(Some(addr), None, true, true).await;
        assert_eq!(decision.route, BridgeRoute::Lan);
        assert_eq!(decision.fallback_reason, BridgeFallbackReason::None);
    }

    #[tokio::test]
    async fn falls_back_when_permission_denied_or_offline() {
        let offline = select_route(None, None, true, false).await;
        assert_eq!(offline.route, BridgeRoute::RelayFallback);
        assert_eq!(offline.fallback_reason, BridgeFallbackReason::PeerOffline);

        let denied = select_route(None, None, false, true).await;
        assert_eq!(denied.route, BridgeRoute::RelayFallback);
        assert_eq!(
            denied.fallback_reason,
            BridgeFallbackReason::LanPermissionDenied
        );
    }
}
