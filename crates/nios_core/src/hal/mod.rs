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

/// Worker-safe global scope helper for `wasm32` so timers, monotonic clocks,
/// and `fetch` work identically inside both `Window` and `WorkerGlobalScope`.
#[cfg(target_arch = "wasm32")]
pub mod web_global {
    use js_sys::{Date, Function, Promise};
    use wasm_bindgen::{JsCast, JsValue};
    use web_sys::{Request, Window, WorkerGlobalScope};

    enum WebScope {
        Window(Window),
        Worker(WorkerGlobalScope),
    }

    fn current_scope() -> Option<WebScope> {
        let global = js_sys::global();
        if let Ok(win) = global.clone().dyn_into::<Window>() {
            return Some(WebScope::Window(win));
        }
        if let Ok(worker) = global.dyn_into::<WorkerGlobalScope>() {
            return Some(WebScope::Worker(worker));
        }
        None
    }

    pub fn set_timeout(cb: &Function, delay_ms: i32) -> Result<i32, JsValue> {
        match current_scope() {
            Some(WebScope::Window(w)) => {
                w.set_timeout_with_callback_and_timeout_and_arguments_0(cb, delay_ms)
            }
            Some(WebScope::Worker(w)) => {
                w.set_timeout_with_callback_and_timeout_and_arguments_0(cb, delay_ms)
            }
            None => Err(JsValue::from_str("No Window or WorkerGlobalScope available")),
        }
    }

    pub fn clear_timeout(id: i32) {
        match current_scope() {
            Some(WebScope::Window(w)) => w.clear_timeout_with_handle(id),
            Some(WebScope::Worker(w)) => w.clear_timeout_with_handle(id),
            None => {}
        }
    }

    pub fn performance_now() -> f64 {
        match current_scope() {
            Some(WebScope::Window(w)) => w
                .performance()
                .map_or_else(Date::now, |perf| perf.now()),
            Some(WebScope::Worker(w)) => w
                .performance()
                .map_or_else(Date::now, |perf| perf.now()),
            None => Date::now(),
        }
    }

    pub fn fetch_with_request(req: &Request) -> Result<Promise, JsValue> {
        match current_scope() {
            Some(WebScope::Window(w)) => Ok(w.fetch_with_request(req)),
            Some(WebScope::Worker(w)) => Ok(w.fetch_with_request(req)),
            None => Err(JsValue::from_str("No Window or WorkerGlobalScope available")),
        }
    }
}
