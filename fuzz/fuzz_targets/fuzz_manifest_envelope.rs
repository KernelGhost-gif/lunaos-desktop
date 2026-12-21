#![no_main]
use libfuzzer_sys::fuzz_target;
use luna_launchd::verify_signed_metadata;
use sha2::{Digest, Sha256};

fuzz_target!(|data: &[u8]| {
    if data.len() > 128 * 1024 || data.len() < 96 {
        return;
    }
    let public_key: [u8; 32] = data[0..32].try_into().expect("fixed slice");
    let signature = &data[32..96];
    let tail = &data[96..];
    let split = tail.len() / 2;
    let raw_payload = &tail[..split];
    let package = &tail[split..];
    let result = verify_signed_metadata(raw_payload, signature, &public_key, "fuzz-trusted-key-0001", package, 0, 1);
    if let Ok(verified) = result {
        let expected: [u8; 32] = Sha256::digest(raw_payload).into();
        assert_eq!(verified.raw_payload_sha256(), &expected);
        assert!(verified.metadata_version() > 0);
        assert!(verified.expires_at() > 1);
        assert_eq!(verified.manifest().package_digest.len(), 71);
    }
});
