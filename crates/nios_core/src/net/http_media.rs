use super::envelope::NetError;

#[derive(Debug, Clone)]
pub struct HttpMediaDownloadOutcome {
    pub status_code: u16,
    pub bytes: Option<Vec<u8>>,
}

#[cfg(not(target_arch = "wasm32"))]
mod imp {
    use std::sync::OnceLock;
    use std::time::Duration;

    use futures_util::StreamExt;
    use serde_json::json;
    use tokio::io::AsyncWriteExt;

    use super::*;
    use crate::net::ws_actor::shared_runtime;

    static HTTP_CLIENT: OnceLock<reqwest::Client> = OnceLock::new();

    fn client() -> Result<&'static reqwest::Client, NetError> {
        if let Some(existing) = HTTP_CLIENT.get() {
            return Ok(existing);
        }
        let built = reqwest::Client::builder()
            .connect_timeout(Duration::from_secs(30))
            .pool_idle_timeout(Duration::from_secs(60))
            .build()
            .map_err(|e| NetError::Transport(format!("HTTP client init failed: {e}")))?;
        let _ = HTTP_CLIENT.set(built);
        Ok(HTTP_CLIENT.get().expect("HTTP client initialized"))
    }

    /// Streams authenticated `/api/files/download` directly into `dest_partial_path` (if provided)
    /// without buffering entire media files in memory, or returns raw bytes if `dest_partial_path` is None.
    pub async fn download_authenticated_media(
        origin: String,
        token: String,
        file_path: String,
        dest_partial_path: Option<String>,
    ) -> Result<HttpMediaDownloadOutcome, NetError> {
        let rt = shared_runtime()?;
        let join = rt.spawn(async move {
            let trimmed_origin = origin.trim().trim_end_matches('/');
            let url = format!("{trimmed_origin}/api/files/download");
            let body = json!({
                "token": token,
                "file_path": file_path,
            });
            let resp = client()?
                .post(url)
                .header("Authorization", format!("Bearer {token}"))
                .json(&body)
                .send()
                .await
                .map_err(|e| NetError::Transport(format!("HTTP media request failed: {e}")))?;

            let status = resp.status().as_u16();
            if status != 200 {
                // Drain error body silently so connection can be reused cleanly.
                let mut stream = resp.bytes_stream();
                while let Some(chunk) = stream.next().await {
                    if chunk.is_err() {
                        break;
                    }
                }
                return Ok(HttpMediaDownloadOutcome {
                    status_code: status,
                    bytes: None,
                });
            }

            if let Some(partial_path) = dest_partial_path {
                if let Some(parent) = std::path::Path::new(&partial_path).parent() {
                    if !parent.as_os_str().is_empty() {
                        tokio::fs::create_dir_all(parent)
                            .await
                            .map_err(|e| NetError::Transport(format!("Create media dir failed: {e}")))?;
                    }
                }
                let mut file = tokio::fs::File::create(&partial_path)
                    .await
                    .map_err(|e| NetError::Transport(format!("Create partial file failed: {e}")))?;
                let mut stream = resp.bytes_stream();
                while let Some(chunk_res) =
                    tokio::time::timeout(Duration::from_secs(60), stream.next())
                        .await
                        .map_err(|_| NetError::Timeout)?
                {
                    let chunk = chunk_res
                        .map_err(|e| NetError::Transport(format!("HTTP stream read failed: {e}")))?;
                    file.write_all(&chunk)
                        .await
                        .map_err(|e| NetError::Transport(format!("Write media chunk failed: {e}")))?;
                }
                file.flush()
                    .await
                    .map_err(|e| NetError::Transport(format!("Flush partial file failed: {e}")))?;
                return Ok(HttpMediaDownloadOutcome {
                    status_code: 200,
                    bytes: None,
                });
            }

            let all = tokio::time::timeout(Duration::from_secs(60), resp.bytes())
                .await
                .map_err(|_| NetError::Timeout)?
                .map_err(|e| NetError::Transport(format!("HTTP body read failed: {e}")))?;
            Ok(HttpMediaDownloadOutcome {
                status_code: 200,
                bytes: Some(all.to_vec()),
            })
        });

        join.await
            .map_err(|e| NetError::Transport(format!("HTTP media task join failed: {e}")))?
    }
}

#[cfg(target_arch = "wasm32")]
mod imp {
    use std::cell::Cell;
    use std::rc::Rc;

    use js_sys::Uint8Array;
    use serde_json::json;
    use wasm_bindgen::closure::Closure;
    use wasm_bindgen::{JsCast, JsValue};
    use wasm_bindgen_futures::JsFuture;
    use web_sys::{AbortController, Headers, Request, RequestInit, RequestMode, Response, Window};

    use super::*;

    const FETCH_HEADERS_TIMEOUT_MS: i32 = 30_000;
    const FETCH_BODY_TIMEOUT_MS: i32 = 60_000;

    struct AbortTimeoutGuard {
        window: Window,
        controller: AbortController,
        timer_id: Option<i32>,
        _cb: Closure<dyn FnMut()>,
    }

    impl AbortTimeoutGuard {
        fn new(window: Window, timeout_ms: i32, timed_out: Rc<Cell<bool>>) -> Result<Self, NetError> {
            let controller = AbortController::new()
                .map_err(|e| NetError::Transport(format!("AbortController init failed: {e:?}")))?;
            let ctrl_clone = controller.clone();
            let cb = Closure::wrap(Box::new(move || {
                timed_out.set(true);
                ctrl_clone.abort();
            }) as Box<dyn FnMut()>);
            let timer_id = window
                .set_timeout_with_callback_and_timeout_and_arguments_0(
                    cb.as_ref().unchecked_ref(),
                    timeout_ms,
                )
                .ok();
            Ok(Self {
                window,
                controller,
                timer_id,
                _cb: cb,
            })
        }

        fn signal(&self) -> web_sys::AbortSignal {
            self.controller.signal()
        }
    }

    impl Drop for AbortTimeoutGuard {
        fn drop(&mut self) {
            if let Some(id) = self.timer_id.take() {
                self.window.clear_timeout_with_handle(id);
            }
        }
    }

    /// Downloads authenticated `/api/files/download` via Fetch with `AbortController`
    /// timeouts (30s headers, 60s body). Note: buffers response bytes before
    /// handing `Vec<u8>` to Dart's cache layer; streaming to OPFS/IDB is deferred.
    pub async fn download_authenticated_media(
        origin: String,
        token: String,
        file_path: String,
        _dest_partial_path: Option<String>,
    ) -> Result<HttpMediaDownloadOutcome, NetError> {
        let window = web_sys::window()
            .ok_or_else(|| NetError::Transport("Browser Window unavailable".to_owned()))?;
        let trimmed_origin = origin.trim().trim_end_matches('/');
        let url = format!("{trimmed_origin}/api/files/download");

        let headers =
            Headers::new().map_err(|e| NetError::Transport(format!("Headers init failed: {e:?}")))?;
        headers
            .set("Content-Type", "application/json")
            .map_err(|e| NetError::Transport(format!("Header set failed: {e:?}")))?;
        headers
            .set("Authorization", &format!("Bearer {token}"))
            .map_err(|e| NetError::Transport(format!("Header set failed: {e:?}")))?;

        let body = json!({
            "token": token,
            "file_path": file_path,
        })
        .to_string();

        let timed_out = Rc::new(Cell::new(false));
        let headers_guard = AbortTimeoutGuard::new(
            window.clone(),
            FETCH_HEADERS_TIMEOUT_MS,
            Rc::clone(&timed_out),
        )?;

        let init = RequestInit::new();
        init.set_method("POST");
        init.set_mode(RequestMode::Cors);
        init.set_headers(&headers);
        init.set_body(&JsValue::from_str(&body));
        init.set_signal(Some(&headers_guard.signal()));

        let request = Request::new_with_str_and_init(&url, &init)
            .map_err(|e| NetError::Transport(format!("Request build failed: {e:?}")))?;
        let resp_val = match JsFuture::from(window.fetch_with_request(&request)).await {
            Ok(v) => v,
            Err(e) => {
                if timed_out.get() {
                    return Err(NetError::Timeout);
                }
                return Err(NetError::Transport(format!("Fetch failed: {e:?}")));
            }
        };
        drop(headers_guard);

        let resp: Response = resp_val
            .dyn_into()
            .map_err(|_| NetError::Transport("Expected Fetch Response".to_owned()))?;
        let status = resp.status();
        if status != 200 {
            return Ok(HttpMediaDownloadOutcome {
                status_code: status,
                bytes: None,
            });
        }

        let body_timed_out = Rc::new(Cell::new(false));
        let body_guard = AbortTimeoutGuard::new(
            window,
            FETCH_BODY_TIMEOUT_MS,
            Rc::clone(&body_timed_out),
        )?;
        let ab_promise = resp
            .array_buffer()
            .map_err(|e| NetError::Transport(format!("array_buffer failed: {e:?}")))?;
        let ab = match JsFuture::from(ab_promise).await {
            Ok(v) => v,
            Err(e) => {
                if body_timed_out.get() {
                    return Err(NetError::Timeout);
                }
                return Err(NetError::Transport(format!("Read array_buffer failed: {e:?}")));
            }
        };
        drop(body_guard);

        let bytes = Uint8Array::new(&ab).to_vec();
        Ok(HttpMediaDownloadOutcome {
            status_code: 200,
            bytes: Some(bytes),
        })
    }
}

pub use imp::download_authenticated_media;
