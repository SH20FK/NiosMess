//! Android JNI bridge for `com.niosmess.pulse.NiosCoreJni`.
//!
//! Invoked directly from Kotlin (`NiosBackgroundDaemonService` and
//! `NiosFirebaseMessagingService`) without initializing a FlutterEngine or
//! Dart VM.

use jni::objects::{JClass, JString};
use jni::sys::{jboolean, jstring, JNI_FALSE, JNI_TRUE};
use jni::JNIEnv;

use super::{
    daemon_ingest_fcm_push, daemon_is_running, daemon_start, daemon_status, daemon_stop,
    daemon_update,
};

fn to_jstring(env: &JNIEnv<'_>, text: &str) -> jstring {
    match env.new_string(text) {
        Ok(s) => s.into_raw(),
        Err(_) => std::ptr::null_mut(),
    }
}

#[no_mangle]
pub extern "system" fn Java_com_niosmess_pulse_NiosCoreJni_nativeDaemonStart(
    _env: JNIEnv<'_>,
    _class: JClass<'_>,
    wake_lock: jboolean,
) -> jboolean {
    match daemon_start(wake_lock != JNI_FALSE) {
        Ok(st) if st.running => JNI_TRUE,
        _ => JNI_FALSE,
    }
}

#[no_mangle]
pub extern "system" fn Java_com_niosmess_pulse_NiosCoreJni_nativeDaemonUpdate(
    _env: JNIEnv<'_>,
    _class: JClass<'_>,
    wake_lock: jboolean,
) -> jboolean {
    match daemon_update(wake_lock != JNI_FALSE) {
        Ok(st) if st.running => JNI_TRUE,
        _ => JNI_FALSE,
    }
}

#[no_mangle]
pub extern "system" fn Java_com_niosmess_pulse_NiosCoreJni_nativeDaemonStop(
    _env: JNIEnv<'_>,
    _class: JClass<'_>,
) -> jboolean {
    match daemon_stop() {
        Ok(_) => JNI_TRUE,
        Err(_) => JNI_FALSE,
    }
}

#[no_mangle]
pub extern "system" fn Java_com_niosmess_pulse_NiosCoreJni_nativeDaemonIsRunning(
    _env: JNIEnv<'_>,
    _class: JClass<'_>,
) -> jboolean {
    if daemon_is_running() {
        JNI_TRUE
    } else {
        JNI_FALSE
    }
}

#[no_mangle]
pub extern "system" fn Java_com_niosmess_pulse_NiosCoreJni_nativeDaemonIngestFcm(
    mut env: JNIEnv<'_>,
    _class: JClass<'_>,
    payload_json: JString<'_>,
) -> jstring {
    let Ok(rust_payload) = env.get_string(&payload_json) else {
        return to_jstring(&env, r#"{"show":false,"suppressed_reason":"invalid_utf8"}"#);
    };
    let payload_str: String = rust_payload.into();
    match daemon_ingest_fcm_push(&payload_str) {
        Ok(decision) => {
            let serialized = serde_json::to_string(&decision)
                .unwrap_or_else(|_| r#"{"show":false,"suppressed_reason":"encode_error"}"#.to_owned());
            to_jstring(&env, &serialized)
        }
        Err(_) => to_jstring(&env, r#"{"show":false,"suppressed_reason":"invalid_payload"}"#),
    }
}

#[no_mangle]
pub extern "system" fn Java_com_niosmess_pulse_NiosCoreJni_nativeDaemonStatusJson(
    env: JNIEnv<'_>,
    _class: JClass<'_>,
) -> jstring {
    match daemon_status() {
        Ok(status) => {
            let serialized = serde_json::to_string(&status).unwrap_or_else(|_| "{}".to_owned());
            to_jstring(&env, &serialized)
        }
        Err(_) => to_jstring(&env, "{}"),
    }
}
