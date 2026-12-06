use std::collections::HashMap;

use base64::engine::general_purpose::STANDARD as BASE64;
use base64::Engine;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use zeroize::Zeroizing;

use super::ordinary::{decode_b64, decode_b64_32};
use super::primitives::{
    aes_gcm_open_aad, aes_gcm_seal_aad, hkdf_sha256, sha256_raw, x25519_generate_keypair,
    x25519_public_from_seed, x25519_shared_secret,
};
use super::E2eeError;

const MAX_SKIPPED_MESSAGES: i64 = 100;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DrHeader {
    pub dh: String,
    pub pn: i64,
    pub n: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct DrMetadata {
    #[serde(rename = "t")]
    pub msg_type: String,
    #[serde(rename = "c", skip_serializing_if = "Option::is_none")]
    pub content: Option<String>,
    #[serde(rename = "n", skip_serializing_if = "Option::is_none")]
    pub file_name: Option<String>,
    #[serde(rename = "d", skip_serializing_if = "Option::is_none")]
    pub file_data: Option<String>,
}

/// Wire/persistence-compatible Double Ratchet session state matching Dart `DoubleRatchetSession.toJson`.
#[derive(Clone, Serialize, Deserialize)]
pub struct DrSessionState {
    #[serde(rename = "ratKey")]
    pub rat_key: String,
    #[serde(rename = "dhsSeed")]
    pub dhs_seed: Option<String>,
    #[serde(rename = "dhrKey")]
    pub dhr_key: String,
    #[serde(rename = "chnKsx")]
    pub chn_ksx: Option<String>,
    #[serde(rename = "chnKrx")]
    pub chn_krx: Option<String>,
    #[serde(rename = "numSnt", default)]
    pub num_snt: i64,
    #[serde(rename = "numRcv", default)]
    pub num_rcv: i64,
    #[serde(rename = "prvNum", default)]
    pub prv_num: i64,
    #[serde(rename = "skipKs", default)]
    pub skip_ks: HashMap<String, String>,
    #[serde(rename = "keyVal")]
    pub key_val: String,
    #[serde(rename = "prvKey")]
    pub prv_key: Option<String>,
    #[serde(rename = "peerStaticEd", default)]
    pub peer_static_ed: String,
    #[serde(rename = "peerStaticDh", default)]
    pub peer_static_dh: String,
}

#[derive(Debug, Clone)]
pub struct DrEncryptOutcome {
    pub session_json: String,
    pub header_b64: String,
    pub ciphertext: Vec<u8>,
}

#[derive(Debug, Clone)]
pub struct DrDecryptOutcome {
    pub found: bool,
    pub session_json: String,
    pub msg_type: Option<String>,
    pub content: Option<String>,
    pub file_name: Option<String>,
    pub file_data: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DrVisualWord {
    pub word: String,
    pub color: String,
}

fn kdfrk(rat_key: &[u8; 32], dh_out: &[u8; 32]) -> Result<(Zeroizing<[u8; 32]>, Zeroizing<[u8; 32]>), E2eeError> {
    let raw = hkdf_sha256(dh_out, rat_key, b"KDF_RK", 64)?;
    let mut new_root = Zeroizing::new([0u8; 32]);
    let mut new_chain = Zeroizing::new([0u8; 32]);
    new_root.copy_from_slice(&raw[..32]);
    new_chain.copy_from_slice(&raw[32..64]);
    Ok((new_root, new_chain))
}

fn kdfck(chain_key: &[u8; 32]) -> Result<(Zeroizing<[u8; 32]>, Zeroizing<[u8; 32]>), E2eeError> {
    let raw = hkdf_sha256(chain_key, &[], b"KDF_CK", 64)?;
    let mut new_chain = Zeroizing::new([0u8; 32]);
    let mut msg_key = Zeroizing::new([0u8; 32]);
    new_chain.copy_from_slice(&raw[..32]);
    msg_key.copy_from_slice(&raw[32..64]);
    Ok((new_chain, msg_key))
}

pub fn compute_master_verification_key(
    static_dh_secret: &[u8; 32],
    our_static_pub: &[u8; 32],
    their_static_pub: &[u8; 32],
) -> Result<Zeroizing<[u8; 32]>, E2eeError> {
    let mut salt = [0u8; 64];
    if our_static_pub <= their_static_pub {
        salt[..32].copy_from_slice(our_static_pub);
        salt[32..].copy_from_slice(their_static_pub);
    } else {
        salt[..32].copy_from_slice(their_static_pub);
        salt[32..].copy_from_slice(our_static_pub);
    }
    let derived = hkdf_sha256(
        static_dh_secret,
        &salt,
        b"NiosMess-Master-Verification-v1",
        32,
    )?;
    let mut out = Zeroizing::new([0u8; 32]);
    out.copy_from_slice(&derived);
    Ok(out)
}

pub fn initiate_session(
    our_static_seed: &[u8; 32],
    their_static_pub: &[u8; 32],
    peer_static_ed_b64: &str,
) -> Result<DrSessionState, E2eeError> {
    let our_static_pub = x25519_public_from_seed(our_static_seed);
    let dh_out = x25519_shared_secret(our_static_seed, their_static_pub)?;
    let (mut rat_key, chn_krx) = kdfrk(&dh_out, &dh_out)?;

    let (dhs_seed, _) = x25519_generate_keypair()?;
    let dh_out2 = x25519_shared_secret(&dhs_seed, their_static_pub)?;
    let (new_root, chn_ksx) = kdfrk(&rat_key, &dh_out2)?;
    rat_key = new_root;

    let key_val = compute_master_verification_key(&dh_out, &our_static_pub, their_static_pub)?;

    Ok(DrSessionState {
        rat_key: BASE64.encode(&*rat_key),
        dhs_seed: Some(BASE64.encode(&*dhs_seed)),
        dhr_key: BASE64.encode(their_static_pub),
        chn_ksx: Some(BASE64.encode(&*chn_ksx)),
        chn_krx: Some(BASE64.encode(&*chn_krx)),
        num_snt: 0,
        num_rcv: 0,
        prv_num: 0,
        skip_ks: HashMap::new(),
        key_val: BASE64.encode(&*key_val),
        prv_key: None,
        peer_static_ed: peer_static_ed_b64.to_owned(),
        peer_static_dh: String::new(),
    })
}

pub fn respond_session(
    our_static_seed: &[u8; 32],
    their_static_pub: &[u8; 32],
    their_ephemeral_pub: &[u8; 32],
    peer_static_ed_b64: &str,
) -> Result<DrSessionState, E2eeError> {
    let our_static_pub = x25519_public_from_seed(our_static_seed);
    let dh_out1 = x25519_shared_secret(our_static_seed, their_static_pub)?;
    let (rat_key, _) = kdfrk(&dh_out1, &dh_out1)?;

    let dh_out2 = x25519_shared_secret(our_static_seed, their_ephemeral_pub)?;
    let (mut rat_key, chn_krx) = kdfrk(&rat_key, &dh_out2)?;

    let (dhs_seed, _) = x25519_generate_keypair()?;
    let dh_out3 = x25519_shared_secret(&dhs_seed, their_ephemeral_pub)?;
    let (new_root, chn_ksx) = kdfrk(&rat_key, &dh_out3)?;
    rat_key = new_root;

    let key_val = compute_master_verification_key(&dh_out1, &our_static_pub, their_static_pub)?;

    Ok(DrSessionState {
        rat_key: BASE64.encode(&*rat_key),
        dhs_seed: Some(BASE64.encode(&*dhs_seed)),
        dhr_key: BASE64.encode(their_ephemeral_pub),
        chn_ksx: Some(BASE64.encode(&*chn_ksx)),
        chn_krx: Some(BASE64.encode(&*chn_krx)),
        num_snt: 0,
        num_rcv: 0,
        prv_num: 0,
        skip_ks: HashMap::new(),
        key_val: BASE64.encode(&*key_val),
        prv_key: None,
        peer_static_ed: peer_static_ed_b64.to_owned(),
        peer_static_dh: String::new(),
    })
}

pub fn complete_handshake(
    pending: &DrSessionState,
    their_ephemeral_pub: &[u8; 32],
    peer_static_ed_b64: &str,
) -> Result<DrSessionState, E2eeError> {
    let dhs_b64 = pending
        .dhs_seed
        .as_deref()
        .ok_or_else(|| E2eeError::InvalidKey("No DH private key in pending session".to_owned()))?;
    let dhs_seed = decode_b64_32(dhs_b64)?;
    let dh_out = x25519_shared_secret(&dhs_seed, their_ephemeral_pub)?;
    let (rat_key, chn_ksx) = kdfrk(&dh_out, &dh_out)?;
    Ok(DrSessionState {
        rat_key: BASE64.encode(&*rat_key),
        dhs_seed: pending.dhs_seed.clone(),
        dhr_key: BASE64.encode(their_ephemeral_pub),
        chn_ksx: Some(BASE64.encode(&*chn_ksx)),
        chn_krx: pending.chn_krx.clone(),
        num_snt: 0,
        num_rcv: 0,
        prv_num: 0,
        skip_ks: HashMap::new(),
        key_val: pending.key_val.clone(),
        prv_key: None,
        peer_static_ed: peer_static_ed_b64.to_owned(),
        peer_static_dh: String::new(),
    })
}

fn skip_ks(session: &mut DrSessionState, until: i64) -> Result<(), E2eeError> {
    if session.num_rcv + MAX_SKIPPED_MESSAGES < until {
        return Err(E2eeError::TooManySkippedMessages);
    }
    let Some(chn_krx_b64) = session.chn_krx.clone() else {
        return Ok(());
    };
    let mut chain = decode_b64_32(&chn_krx_b64)?;
    while session.num_rcv < until {
        let (next_chain, msg_key) = kdfck(&chain)?;
        chain = next_chain;
        let slot_key = format!("{}_{}", session.dhr_key, session.num_rcv);
        session.skip_ks.insert(slot_key, BASE64.encode(&*msg_key));
        session.num_rcv += 1;
    }
    session.chn_krx = Some(BASE64.encode(&*chain));
    Ok(())
}

fn dh_ratchet(session: &mut DrSessionState, header: &DrHeader) -> Result<(), E2eeError> {
    session.prv_num = session.num_snt;
    session.num_snt = 0;
    session.num_rcv = 0;
    let dhr_bytes = decode_b64_32(&header.dh)?;
    session.dhr_key = BASE64.encode(&*dhr_bytes);

    let dhs_b64 = session
        .dhs_seed
        .as_deref()
        .ok_or_else(|| E2eeError::InvalidKey("No DH private key".to_owned()))?;
    let dhs_old = decode_b64_32(dhs_b64)?;
    let mut rat_key = decode_b64_32(&session.rat_key)?;

    let dh_out1 = x25519_shared_secret(&dhs_old, &dhr_bytes)?;
    let (r1, chn_krx) = kdfrk(&rat_key, &dh_out1)?;
    rat_key = r1;
    session.chn_krx = Some(BASE64.encode(&*chn_krx));

    let (new_dhs, _) = x25519_generate_keypair()?;
    session.dhs_seed = Some(BASE64.encode(&*new_dhs));
    let dh_out2 = x25519_shared_secret(&new_dhs, &dhr_bytes)?;
    let (r2, chn_ksx) = kdfrk(&rat_key, &dh_out2)?;
    session.rat_key = BASE64.encode(&*r2);
    session.chn_ksx = Some(BASE64.encode(&*chn_ksx));
    Ok(())
}

pub fn dr_encrypt(
    session_json: &str,
    plaintext: &str,
    message_type: &str,
    file_name: Option<String>,
    file_data: Option<String>,
) -> Result<DrEncryptOutcome, E2eeError> {
    let mut session: DrSessionState = serde_json::from_str(session_json)
        .map_err(|e| E2eeError::InvalidFormat(format!("Invalid DR session JSON: {e}")))?;
    let chn_ksx_b64 = session
        .chn_ksx
        .as_deref()
        .ok_or_else(|| E2eeError::InvalidKey("No sending chain key available".to_owned()))?;
    let dhs_b64 = session
        .dhs_seed
        .as_deref()
        .ok_or_else(|| E2eeError::InvalidKey("No DH private key".to_owned()))?;

    let chn_ksx = decode_b64_32(chn_ksx_b64)?;
    let dhs_seed = decode_b64_32(dhs_b64)?;

    let (new_chain, msg_key) = kdfck(&chn_ksx)?;
    session.chn_ksx = Some(BASE64.encode(&*new_chain));

    let dhs_pub = x25519_public_from_seed(&dhs_seed);
    let header = DrHeader {
        dh: BASE64.encode(dhs_pub),
        pn: session.prv_num,
        n: session.num_snt,
    };
    session.num_snt += 1;

    let metadata = if message_type == "file" {
        json!({
            "t": "file",
            "n": file_name,
            "d": file_data,
        })
    } else {
        json!({
            "t": message_type,
            "c": plaintext,
        })
    };

    let header_bytes =
        serde_json::to_vec(&header).map_err(|e| E2eeError::InvalidFormat(e.to_string()))?;
    let header_b64 = BASE64.encode(&header_bytes);
    let meta_bytes =
        serde_json::to_vec(&metadata).map_err(|e| E2eeError::InvalidFormat(e.to_string()))?;
    let ciphertext = aes_gcm_seal_aad(&msg_key, &meta_bytes, &header_bytes)?;
    let next_session_json =
        serde_json::to_string(&session).map_err(|e| E2eeError::InvalidFormat(e.to_string()))?;

    Ok(DrEncryptOutcome {
        session_json: next_session_json,
        header_b64,
        ciphertext,
    })
}

fn decrypt_metadata_with_key(
    msg_key: &[u8; 32],
    header_bytes: &[u8],
    ciphertext: &[u8],
) -> Option<(String, Option<String>, Option<String>, Option<String>)> {
    let plain = aes_gcm_open_aad(msg_key, ciphertext, header_bytes).ok()?;
    let v: Value = serde_json::from_slice(&plain).ok()?;
    let msg_type = v.get("t")?.as_str()?.to_owned();
    let content = v
        .get("c")
        .or_else(|| v.get("n"))
        .and_then(|s| s.as_str())
        .unwrap_or("")
        .to_owned();
    let file_name = v.get("n").and_then(|s| s.as_str()).map(ToOwned::to_owned);
    let file_data = v.get("d").and_then(|s| s.as_str()).map(ToOwned::to_owned);
    Some((msg_type, Some(content), file_name, file_data))
}

pub fn dr_decrypt_metadata(
    session_json: &str,
    header_b64: &str,
    ciphertext: &[u8],
) -> Result<DrDecryptOutcome, E2eeError> {
    let mut session: DrSessionState = serde_json::from_str(session_json)
        .map_err(|e| E2eeError::InvalidFormat(format!("Invalid DR session JSON: {e}")))?;

    let Ok(header_bytes) = decode_b64(header_b64, None) else {
        return Ok(DrDecryptOutcome {
            found: false,
            session_json: session_json.to_owned(),
            msg_type: None,
            content: None,
            file_name: None,
            file_data: None,
        });
    };
    let Ok(header) = serde_json::from_slice::<DrHeader>(&header_bytes) else {
        return Ok(DrDecryptOutcome {
            found: false,
            session_json: session_json.to_owned(),
            msg_type: None,
            content: None,
            file_name: None,
            file_data: None,
        });
    };

    let mks_key = format!("{}_{}", header.dh, header.n);
    if let Some(msg_key_b64) = session.skip_ks.get(&mks_key).cloned() {
        if let Ok(msg_key) = decode_b64_32(&msg_key_b64) {
            if let Some((msg_type, content, file_name, file_data)) =
                decrypt_metadata_with_key(&msg_key, &header_bytes, ciphertext)
            {
                session.skip_ks.remove(&mks_key);
                let next_json = serde_json::to_string(&session)
                    .map_err(|e| E2eeError::InvalidFormat(e.to_string()))?;
                return Ok(DrDecryptOutcome {
                    found: true,
                    session_json: next_json,
                    msg_type: Some(msg_type),
                    content,
                    file_name,
                    file_data,
                });
            }
        }
        return Ok(DrDecryptOutcome {
            found: false,
            session_json: session_json.to_owned(),
            msg_type: None,
            content: None,
            file_name: None,
            file_data: None,
        });
    }

    let mut tmp = session.clone();
    if header.dh != tmp.dhr_key {
        if skip_ks(&mut tmp, header.pn).is_err() {
            return Ok(DrDecryptOutcome {
                found: false,
                session_json: session_json.to_owned(),
                msg_type: None,
                content: None,
                file_name: None,
                file_data: None,
            });
        }
        if dh_ratchet(&mut tmp, &header).is_err() {
            return Ok(DrDecryptOutcome {
                found: false,
                session_json: session_json.to_owned(),
                msg_type: None,
                content: None,
                file_name: None,
                file_data: None,
            });
        }
    }

    if skip_ks(&mut tmp, header.n).is_err() {
        return Ok(DrDecryptOutcome {
            found: false,
            session_json: session_json.to_owned(),
            msg_type: None,
            content: None,
            file_name: None,
            file_data: None,
        });
    }

    let Some(chn_krx_b64) = tmp.chn_krx.as_deref() else {
        return Ok(DrDecryptOutcome {
            found: false,
            session_json: session_json.to_owned(),
            msg_type: None,
            content: None,
            file_name: None,
            file_data: None,
        });
    };
    let Ok(chn_krx) = decode_b64_32(chn_krx_b64) else {
        return Ok(DrDecryptOutcome {
            found: false,
            session_json: session_json.to_owned(),
            msg_type: None,
            content: None,
            file_name: None,
            file_data: None,
        });
    };
    let Ok((new_chain, msg_key)) = kdfck(&chn_krx) else {
        return Ok(DrDecryptOutcome {
            found: false,
            session_json: session_json.to_owned(),
            msg_type: None,
            content: None,
            file_name: None,
            file_data: None,
        });
    };
    tmp.chn_krx = Some(BASE64.encode(&*new_chain));
    tmp.num_rcv += 1;

    if let Some((msg_type, content, file_name, file_data)) =
        decrypt_metadata_with_key(&msg_key, &header_bytes, ciphertext)
    {
        let next_json = serde_json::to_string(&tmp)
            .map_err(|e| E2eeError::InvalidFormat(e.to_string()))?;
        return Ok(DrDecryptOutcome {
            found: true,
            session_json: next_json,
            msg_type: Some(msg_type),
            content,
            file_name,
            file_data,
        });
    }

    Ok(DrDecryptOutcome {
        found: false,
        session_json: session_json.to_owned(),
        msg_type: None,
        content: None,
        file_name: None,
        file_data: None,
    })
}

pub fn visual_words(key_val: &[u8]) -> Vec<DrVisualWord> {
    const WORDS: [&str; 64] = [
        "acid", "apex", "aqua", "atom", "band", "bark", "beta", "bolt",
        "born", "calm", "clay", "coal", "core", "cube", "dark", "dawn",
        "dusk", "echo", "edge", "envy", "epic", "fade", "film", "flow",
        "flux", "glow", "gold", "grid", "hawk", "haze", "hint", "icon",
        "iron", "jade", "jolt", "keen", "kept", "lava", "leaf", "lime",
        "lion", "maze", "mist", "moon", "neon", "node", "nova", "opal",
        "open", "path", "pave", "peak", "rift", "rust", "sand", "silk",
        "star", "tide", "toad", "volt", "wave", "wolf", "zeno", "zinc",
    ];
    const COLORS: [&str; 8] = [
        "red", "green", "yellow", "blue", "purple", "cyan", "orange", "teal",
    ];
    let digest = sha256_raw(key_val);
    (0..12)
        .map(|i| {
            let w_idx = (digest[i * 2] & 0x3F) as usize;
            let c_idx = (digest[i * 2 + 1] & 0x07) as usize;
            DrVisualWord {
                word: WORDS[w_idx].to_owned(),
                color: COLORS[c_idx].to_owned(),
            }
        })
        .collect()
}

pub fn secret_safety_number(
    own_dh_pub_b64: &str,
    own_ed_pub_b64: &str,
    peer_dh_pub_b64: &str,
    peer_ed_pub_b64: &str,
) -> String {
    let mut identities = [
        format!("{own_dh_pub_b64}:{own_ed_pub_b64}"),
        format!("{peer_dh_pub_b64}:{peer_ed_pub_b64}"),
    ];
    identities.sort();
    let payload = json!(["NiosMess/secret/2", identities[0], identities[1]]).to_string();
    let digest = sha256_raw(payload.as_bytes());
    let hex_upper: String = digest.iter().map(|b| format!("{b:02X}")).collect();
    let groups: Vec<&str> = (0..hex_upper.len())
        .step_by(4)
        .map(|i| &hex_upper[i..(i + 4).min(hex_upper.len())])
        .collect();
    groups.join(" ")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn dr_handshake_out_of_order_skip_and_safety_words_work() {
        let (alice_static, alice_static_pub) = x25519_generate_keypair().unwrap();
        let (bob_static, bob_static_pub) = x25519_generate_keypair().unwrap();

        let alice_session = initiate_session(&alice_static, &bob_static_pub, "bob_ed").unwrap();
        let alice_eph_seed = decode_b64_32(alice_session.dhs_seed.as_deref().unwrap()).unwrap();
        let alice_eph_pub = x25519_public_from_seed(&alice_eph_seed);
        let bob_session = respond_session(
            &bob_static,
            &alice_static_pub,
            &alice_eph_pub,
            "alice_ed",
        )
        .unwrap();
        assert_eq!(alice_session.key_val, bob_session.key_val);

        let alice_json = serde_json::to_string(&alice_session).unwrap();
        let mut bob_json = serde_json::to_string(&bob_session).unwrap();

        let enc1 = dr_encrypt(&alice_json, "msg-1", "txt", None, None).unwrap();
        let enc2 = dr_encrypt(&enc1.session_json, "msg-2-oob", "txt", None, None).unwrap();

        // Deliver msg-2 first (out of order), then msg-1 (must hit skip_ks)!
        let dec2 = dr_decrypt_metadata(&bob_json, &enc2.header_b64, &enc2.ciphertext).unwrap();
        assert!(dec2.found);
        assert_eq!(dec2.content.as_deref(), Some("msg-2-oob"));
        bob_json = dec2.session_json;

        let dec1 = dr_decrypt_metadata(&bob_json, &enc1.header_b64, &enc1.ciphertext).unwrap();
        assert!(dec1.found);
        assert_eq!(dec1.content.as_deref(), Some("msg-1"));
        bob_json = dec1.session_json;

        // Replay of msg-1 must fail safely
        let replay = dr_decrypt_metadata(&bob_json, &enc1.header_b64, &enc1.ciphertext).unwrap();
        assert!(!replay.found);

        // Responder -> Initiator reply triggers DH ratchet on Alice's side
        let reply = dr_encrypt(&bob_json, "bob-reply", "txt", None, None).unwrap();
        let dec_reply = dr_decrypt_metadata(&enc2.session_json, &reply.header_b64, &reply.ciphertext).unwrap();
        assert!(dec_reply.found);
        assert_eq!(dec_reply.content.as_deref(), Some("bob-reply"));

        // Verify complete_handshake produces valid state shape matching Dart's DoubleRatchetService.completeHandshake
        let (eph_s, eph_p) = x25519_generate_keypair().unwrap();
        drop(eph_s);
        let completed = complete_handshake(&alice_session, &eph_p, "bob_ed").unwrap();
        assert_eq!(completed.dhr_key, BASE64.encode(eph_p));
        assert_eq!(completed.key_val, alice_session.key_val);

        // Visual words & symmetric safety number
        let kv = decode_b64_32(&alice_session.key_val).unwrap();
        let words = visual_words(&*kv);
        assert_eq!(words.len(), 12);
        let sn_a = secret_safety_number("a_dh", "a_ed", "b_dh", "b_ed");
        let sn_b = secret_safety_number("b_dh", "b_ed", "a_dh", "a_ed");
        assert_eq!(sn_a, sn_b);
        assert_eq!(sn_a.split(' ').count(), 16);
    }
}
