/// Canonical lexicographic message order key matching `EncryptedHistoryArchive.orderKey`.
///
/// Format: `m:<account_id>:<chat_id>:<20-digit sign-encoded micros>:<0|1 pending>:<20-digit id>:<raw_id>`
pub fn encode_signed_number(value: i64) -> String {
    let abs = value.unsigned_abs();
    let digits = format!("{abs:020}");
    if value >= 0 {
        format!("1{digits}")
    } else {
        let mut inverted = String::with_capacity(21);
        inverted.push('0');
        for b in digits.bytes() {
            let d = b - b'0';
            inverted.push((b'0' + (9 - d)) as char);
        }
        inverted
    }
}

pub fn build_order_key(
    account_id: i64,
    chat_id: i64,
    sent_micros: i64,
    is_pending: bool,
    msg_id: i64,
) -> String {
    let pending_flag = if msg_id < 0 || is_pending { 1 } else { 0 };
    let tie_id = if pending_flag == 1 {
        msg_id.saturating_abs()
    } else {
        msg_id
    };
    format!(
        "m:{account_id}:{chat_id}:{}:{pending_flag}:{}:{msg_id}",
        encode_signed_number(sent_micros),
        encode_signed_number(tie_id)
    )
}

pub fn resolve_client_id(
    account_id: i64,
    chat_id: i64,
    msg_id: i64,
    client_msg_id: Option<&str>,
) -> Option<String> {
    if let Some(id) = client_msg_id.map(str::trim).filter(|s| !s.is_empty()) {
        return Some(id.to_owned());
    }
    if msg_id < 0 {
        return Some(format!("normal:{account_id}:{chat_id}:{msg_id}"));
    }
    None
}
