#![no_main]
use libfuzzer_sys::fuzz_target;
use luna_portald::{parse_bounded_frame, CapabilityGrant, GrantScope, GrantState, PeerIdentity, PortalError};

fuzz_target!(|data: &[u8]| {
    if let Ok(frame) = parse_bounded_frame(data) {
        assert!(frame.len() <= luna_portald::MAX_IPC_FRAME);
        if frame.first().copied().unwrap_or(0) & 1 == 0 {
            let peer = PeerIdentity {
                app_id: "org.lunaos.fuzz".to_owned(),
                instance_id: [3;16],
                peer_uid: 1000,
                peer_pid: 123,
                peer_start_time: 9,
            };
            let mut grant = CapabilityGrant::issue([7;32], &peer, "resource:fuzz", GrantScope::Once, 1, 100).unwrap();
            if frame.first().copied().unwrap_or(0) & 2 != 0 {
                grant.revoke();
                assert_eq!(grant.authorize(&[7;32], &peer, "resource:fuzz", 2), Err(PortalError::Revoked));
                assert_eq!(grant.state(), GrantState::Revoked);
            } else {
                assert_eq!(grant.authorize(&[7;32], &peer, "resource:fuzz", 2), Ok(()));
                assert_eq!(grant.state(), GrantState::Consumed);
                assert_eq!(grant.authorize(&[7;32], &peer, "resource:fuzz", 3), Err(PortalError::Consumed));
            }
        }
    }
});
