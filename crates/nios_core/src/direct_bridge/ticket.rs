//! Compact binary ticket codec for Direct Bridge (~110–180 bytes typical).

use thiserror::Error;

pub const TICKET_VERSION: u8 = 1;
pub const MAX_RELAY_URL_BYTES: usize = 256;
pub const MAX_FILE_NAME_BYTES: usize = 255;
pub const MAX_MIME_TYPE_BYTES: usize = 128;

#[derive(Debug, Error)]
pub enum DirectBridgeError {
    #[error("Invalid ticket: {0}")]
    InvalidTicket(String),
    #[error("Clipboard payload exceeds 256 KiB UTF-8 limit ({size} bytes)")]
    ClipboardTooLarge { size: usize },
    #[error("Transfer cancelled")]
    Cancelled,
    #[error("IO error: {0}")]
    Io(String),
    #[error("Unsupported platform")]
    UnsupportedPlatform,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[repr(u8)]
pub enum BridgeTicketKind {
    File = 0,
    ClipboardText = 1,
    ClipboardPullRequest = 2,
}

impl BridgeTicketKind {
    pub fn from_u8(v: u8) -> Result<Self, DirectBridgeError> {
        match v {
            0 => Ok(Self::File),
            1 => Ok(Self::ClipboardText),
            2 => Ok(Self::ClipboardPullRequest),
            _ => Err(DirectBridgeError::InvalidTicket(format!(
                "Unknown ticket kind: {v}"
            ))),
        }
    }
}

/// Compact transfer descriptor carried inside an existing E2EE Saved Messages envelope.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DirectBridgeTicket {
    pub version: u8,
    pub kind: BridgeTicketKind,
    pub blake3_hash: [u8; 32],
    pub size_bytes: u64,
    pub sender_endpoint_id: [u8; 32],
    pub relay_url: Option<String>,
    pub file_name: Option<String>,
    pub mime_type: Option<String>,
    pub expires_at_ms: u64,
}

fn write_opt_str(
    out: &mut Vec<u8>,
    val: Option<&str>,
    max_len: usize,
    field: &str,
) -> Result<(), DirectBridgeError> {
    match val {
        None => out.extend_from_slice(&0u16.to_le_bytes()),
        Some(s) => {
            let bytes = s.as_bytes();
            if bytes.len() > max_len {
                return Err(DirectBridgeError::InvalidTicket(format!(
                    "{field} exceeds {max_len} bytes"
                )));
            }
            out.extend_from_slice(&(bytes.len() as u16).to_le_bytes());
            out.extend_from_slice(bytes);
        }
    }
    Ok(())
}

fn read_opt_str(
    data: &[u8],
    cursor: &mut usize,
    max_len: usize,
    field: &str,
) -> Result<Option<String>, DirectBridgeError> {
    if *cursor + 2 > data.len() {
        return Err(DirectBridgeError::InvalidTicket(format!(
            "Truncated {field} length"
        )));
    }
    let len = u16::from_le_bytes([data[*cursor], data[*cursor + 1]]) as usize;
    *cursor += 2;
    if len == 0 {
        return Ok(None);
    }
    if len > max_len || *cursor + len > data.len() {
        return Err(DirectBridgeError::InvalidTicket(format!(
            "Invalid {field} bounds"
        )));
    }
    let s = std::str::from_utf8(&data[*cursor..*cursor + len])
        .map_err(|_| DirectBridgeError::InvalidTicket(format!("Invalid UTF-8 in {field}")))?;
    *cursor += len;
    Ok(Some(s.to_owned()))
}

/// Encodes a [`DirectBridgeTicket`] into a compact binary frame.
pub fn encode_ticket(ticket: &DirectBridgeTicket) -> Result<Vec<u8>, DirectBridgeError> {
    if ticket.version != TICKET_VERSION {
        return Err(DirectBridgeError::InvalidTicket(format!(
            "Unsupported ticket version: {}",
            ticket.version
        )));
    }
    let mut out = Vec::with_capacity(140);
    out.push(ticket.version);
    out.push(ticket.kind as u8);
    out.extend_from_slice(&ticket.blake3_hash);
    out.extend_from_slice(&ticket.size_bytes.to_le_bytes());
    out.extend_from_slice(&ticket.sender_endpoint_id);
    out.extend_from_slice(&ticket.expires_at_ms.to_le_bytes());
    write_opt_str(
        &mut out,
        ticket.relay_url.as_deref(),
        MAX_RELAY_URL_BYTES,
        "relay_url",
    )?;
    write_opt_str(
        &mut out,
        ticket.file_name.as_deref(),
        MAX_FILE_NAME_BYTES,
        "file_name",
    )?;
    write_opt_str(
        &mut out,
        ticket.mime_type.as_deref(),
        MAX_MIME_TYPE_BYTES,
        "mime_type",
    )?;
    Ok(out)
}

/// Decodes and validates a binary [`DirectBridgeTicket`].
pub fn decode_ticket(data: &[u8]) -> Result<DirectBridgeTicket, DirectBridgeError> {
    // Fixed header: 1 (ver) + 1 (kind) + 32 (hash) + 8 (size) + 32 (endpoint) + 8 (expires) = 82 bytes
    if data.len() < 82 + 6 {
        return Err(DirectBridgeError::InvalidTicket(
            "Ticket payload too short".to_owned(),
        ));
    }
    let version = data[0];
    if version != TICKET_VERSION {
        return Err(DirectBridgeError::InvalidTicket(format!(
            "Unsupported ticket version: {version}"
        )));
    }
    let kind = BridgeTicketKind::from_u8(data[1])?;
    let mut blake3_hash = [0u8; 32];
    blake3_hash.copy_from_slice(&data[2..34]);
    let mut size_buf = [0u8; 8];
    size_buf.copy_from_slice(&data[34..42]);
    let size_bytes = u64::from_le_bytes(size_buf);
    let mut sender_endpoint_id = [0u8; 32];
    sender_endpoint_id.copy_from_slice(&data[42..74]);
    let mut exp_buf = [0u8; 8];
    exp_buf.copy_from_slice(&data[74..82]);
    let expires_at_ms = u64::from_le_bytes(exp_buf);

    let mut cursor = 82;
    let relay_url = read_opt_str(data, &mut cursor, MAX_RELAY_URL_BYTES, "relay_url")?;
    let file_name = read_opt_str(data, &mut cursor, MAX_FILE_NAME_BYTES, "file_name")?;
    let mime_type = read_opt_str(data, &mut cursor, MAX_MIME_TYPE_BYTES, "mime_type")?;
    if cursor != data.len() {
        return Err(DirectBridgeError::InvalidTicket(
            "Unexpected trailing bytes in ticket".to_owned(),
        ));
    }

    Ok(DirectBridgeTicket {
        version,
        kind,
        blake3_hash,
        size_bytes,
        sender_endpoint_id,
        relay_url,
        file_name,
        mime_type,
        expires_at_ms,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ticket_roundtrip_is_compact() {
        let ticket = DirectBridgeTicket {
            version: TICKET_VERSION,
            kind: BridgeTicketKind::File,
            blake3_hash: [0xAB; 32],
            size_bytes: 500 * 1024 * 1024,
            sender_endpoint_id: [0xCD; 32],
            relay_url: Some("https://relay.ni-os.ru".to_owned()),
            file_name: Some("vacation_4k.mp4".to_owned()),
            mime_type: Some("video/mp4".to_owned()),
            expires_at_ms: 1_800_000_000_000,
        };
        let encoded = encode_ticket(&ticket).unwrap();
        assert!(encoded.len() >= 110 && encoded.len() <= 180);
        let decoded = decode_ticket(&encoded).unwrap();
        assert_eq!(decoded, ticket);
    }

    #[test]
    fn ticket_rejects_bad_version_and_trailing_bytes() {
        let mut bad = vec![2u8; 90];
        assert!(decode_ticket(&bad).is_err());
        bad[0] = 1;
        bad[1] = 0;
        assert!(decode_ticket(&bad).is_err());
    }
}
