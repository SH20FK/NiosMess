//! Unified Native + WebAssembly core for NiosMess.

#[allow(unsafe_code)]
mod frb_generated;

pub mod api;
pub mod crypto;
pub mod daemon;
pub mod direct_bridge;
pub mod e2ee;
pub mod hal;
pub mod media;
pub mod net;
pub mod preview;
pub mod storage;
pub mod ui_vm;
