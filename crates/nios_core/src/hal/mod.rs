use aes_gcm::aead::rand_core::RngCore;
use aes_gcm::aead::OsRng;

/// Active Web-2 compilation target label exposed to runtime diagnostics.
pub const fn runtime_target() -> &'static str {
    if cfg!(target_arch = "wasm32") {
        "wasm32"
    } else if cfg!(target_os = "android") {
        "android"
    } else if cfg!(target_os = "windows") {
        "windows"
    } else if cfg!(target_os = "linux") {
        "linux"
    } else if cfg!(target_os = "macos") {
        "macos"
    } else if cfg!(target_os = "ios") {
        "ios"
    } else {
        "native"
    }
}

/// Fills [dest] using OS/browser CSPRNG (`getrandom` on native & WebCrypto on wasm32).
pub fn fill_random(dest: &mut [u8]) -> Result<(), String> {
    OsRng
        .try_fill_bytes(dest)
        .map_err(|err| format!("CSPRNG entropy failure: {err}"))
}

/// Offloads CPU/file work onto Tokio's blocking pool on native targets while keeping
/// non-COOP browser execution free of `SharedArrayBuffer` WorkerPools on `wasm32`.
#[cfg(not(target_arch = "wasm32"))]
pub async fn run_blocking<F, R>(f: F) -> R
where
    F: FnOnce() -> R + Send + 'static,
    R: Send + 'static,
{
    tokio::task::spawn_blocking(f)
        .await
        .expect("nios_core blocking task panicked")
}

#[cfg(target_arch = "wasm32")]
pub async fn run_blocking<F, R>(f: F) -> R
where
    F: FnOnce() -> R,
{
    f()
}
