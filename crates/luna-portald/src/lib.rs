#![forbid(unsafe_code)]
#![deny(warnings)]

//! Pure portal authorization state machine and bounded IPC frame parser.
//! SCM_RIGHTS transport and peer-credential syscalls are isolated in luna-sys.

use std::fmt;
use subtle::ConstantTimeEq;

pub const MAX_IPC_FRAME: usize = 64 * 1024;
pub const MAX_PASSED_FDS: usize = 4;

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum PortalError {
    InvalidIdentity,
    InvalidGrant,
    Expired,
    Revoked,
    Consumed,
    WrongApplication,
    WrongInstance,
    WrongPeer,
    WrongResource,
    InvalidFrame,
    FrameTooLarge,
    StaleGeneration,
}
impl fmt::Display for PortalError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{self:?}")
    }
}
impl std::error::Error for PortalError {}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct PeerIdentity {
    pub app_id: String,
    pub instance_id: [u8; 16],
    pub peer_uid: u32,
    pub peer_pid: u32,
    pub peer_start_time: u64,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum GrantScope {
    Once,
    ThisSession,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum GrantState {
    Active,
    Revoked,
    Expired,
    Consumed,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CapabilityGrant {
    pub token: [u8; 32],
    pub app_id: String,
    pub instance_id: [u8; 16],
    pub peer_uid: u32,
    pub peer_pid: u32,
    pub peer_start_time: u64,
    pub resource_id: String,
    pub scope: GrantScope,
    pub issued_at: u64,
    pub expires_at: u64,
    state: GrantState,
}

impl CapabilityGrant {
    pub fn issue(
        token: [u8; 32],
        peer: &PeerIdentity,
        resource_id: &str,
        scope: GrantScope,
        issued_at: u64,
        expires_at: u64,
    ) -> Result<Self, PortalError> {
        if peer.app_id.is_empty()
            || resource_id.is_empty()
            || expires_at <= issued_at
            || peer.peer_pid == 0
        {
            return Err(PortalError::InvalidGrant);
        }
        Ok(Self {
            token,
            app_id: peer.app_id.clone(),
            instance_id: peer.instance_id,
            peer_uid: peer.peer_uid,
            peer_pid: peer.peer_pid,
            peer_start_time: peer.peer_start_time,
            resource_id: resource_id.to_owned(),
            scope,
            issued_at,
            expires_at,
            state: GrantState::Active,
        })
    }

    pub fn state(&self) -> GrantState {
        self.state
    }

    pub fn revoke(&mut self) {
        if self.state == GrantState::Active {
            self.state = GrantState::Revoked;
        }
    }

    pub fn authorize(
        &mut self,
        token: &[u8; 32],
        peer: &PeerIdentity,
        resource_id: &str,
        now: u64,
    ) -> Result<(), PortalError> {
        if now >= self.expires_at {
            if self.state == GrantState::Active {
                self.state = GrantState::Expired;
            }
            return Err(PortalError::Expired);
        }
        match self.state {
            GrantState::Revoked => return Err(PortalError::Revoked),
            GrantState::Expired => return Err(PortalError::Expired),
            GrantState::Consumed => return Err(PortalError::Consumed),
            GrantState::Active => {}
        }
        if !constant_time_eq(token, &self.token) {
            return Err(PortalError::InvalidGrant);
        }
        if peer.app_id != self.app_id {
            return Err(PortalError::WrongApplication);
        }
        if peer.instance_id != self.instance_id {
            return Err(PortalError::WrongInstance);
        }
        if peer.peer_uid != self.peer_uid
            || peer.peer_pid != self.peer_pid
            || peer.peer_start_time != self.peer_start_time
        {
            return Err(PortalError::WrongPeer);
        }
        if resource_id != self.resource_id {
            return Err(PortalError::WrongResource);
        }
        if self.scope == GrantScope::Once {
            self.state = GrantState::Consumed;
        }
        Ok(())
    }
}

fn constant_time_eq(a: &[u8; 32], b: &[u8; 32]) -> bool {
    bool::from(a.ct_eq(b))
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct VerifiedAppIdentity {
    pub app_id: String,
    pub publisher: String,
    pub package_digest: String,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum ResourceKind {
    File,
    Camera,
    Microphone,
    ClipboardRead,
    ClipboardWrite,
    ScreenCapture,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum PromptChoice {
    Once,
    ThisSession,
    Deny,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct TrustedPrompt {
    pub app: VerifiedAppIdentity,
    pub resource: ResourceKind,
    pub allowed_choices: [PromptChoice; 3],
    pub trusted_compositor_only: bool,
}

impl TrustedPrompt {
    pub fn new(app: VerifiedAppIdentity, resource: ResourceKind) -> Result<Self, PortalError> {
        if app.app_id.is_empty() || app.publisher.is_empty() || app.package_digest.is_empty() {
            return Err(PortalError::InvalidIdentity);
        }
        Ok(Self {
            app,
            resource,
            allowed_choices: [
                PromptChoice::Once,
                PromptChoice::ThisSession,
                PromptChoice::Deny,
            ],
            trusted_compositor_only: true,
        })
    }
}

pub fn parse_bounded_frame(input: &[u8]) -> Result<&[u8], PortalError> {
    if input.len() < 4 {
        return Err(PortalError::InvalidFrame);
    }
    let length = u32::from_be_bytes([input[0], input[1], input[2], input[3]]) as usize;
    if length > MAX_IPC_FRAME {
        return Err(PortalError::FrameTooLarge);
    }
    if input.len() != length + 4 {
        return Err(PortalError::InvalidFrame);
    }
    Ok(&input[4..])
}

/// Monotonic policy-generation counter for instant bulk revocation.
/// Advancing the epoch immediately invalidates every grant issued under an
/// earlier generation without needing to track or rewrite individual tokens.
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct RevocationEpoch {
    generation: u64,
}

impl RevocationEpoch {
    pub const fn new(initial: u64) -> Self {
        Self {
            generation: initial,
        }
    }

    pub const fn current(self) -> u64 {
        self.generation
    }

    /// Strictly advance the policy generation. Never wraps around on overflow.
    pub fn advance(&mut self) -> Result<u64, PortalError> {
        let next = self
            .generation
            .checked_add(1)
            .ok_or(PortalError::InvalidGrant)?;
        self.generation = next;
        Ok(next)
    }

    /// Validate that a grant's recorded generation matches the active epoch.
    pub fn verify(self, grant_generation: u64) -> Result<(), PortalError> {
        if grant_generation != self.generation {
            return Err(PortalError::StaleGeneration);
        }
        Ok(())
    }
}

/// A capability grant pinned to the policy generation in which it was issued.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct EpochBoundGrant {
    pub grant: CapabilityGrant,
    pub policy_generation: u64,
}

impl EpochBoundGrant {
    pub fn issue(
        epoch: RevocationEpoch,
        token: [u8; 32],
        peer: &PeerIdentity,
        resource_id: &str,
        scope: GrantScope,
        issued_at: u64,
        expires_at: u64,
    ) -> Result<Self, PortalError> {
        let grant = CapabilityGrant::issue(token, peer, resource_id, scope, issued_at, expires_at)?;
        Ok(Self {
            grant,
            policy_generation: epoch.current(),
        })
    }

    pub fn authorize(
        &mut self,
        epoch: RevocationEpoch,
        token: &[u8; 32],
        peer: &PeerIdentity,
        resource_id: &str,
        now: u64,
    ) -> Result<(), PortalError> {
        epoch.verify(self.policy_generation)?;
        self.grant.authorize(token, peer, resource_id, now)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use proptest::prelude::*;

    fn peer(app: &str, instance: u8, pid: u32) -> PeerIdentity {
        PeerIdentity {
            app_id: app.into(),
            instance_id: [instance; 16],
            peer_uid: 1000,
            peer_pid: pid,
            peer_start_time: 42,
        }
    }

    #[test]
    fn once_is_consumed_and_cannot_replay() {
        let p = peer("org.lunaos.editor", 1, 123);
        let mut g =
            CapabilityGrant::issue([7; 32], &p, "file:abc", GrantScope::Once, 1, 100).unwrap();
        assert_eq!(g.authorize(&[7; 32], &p, "file:abc", 2), Ok(()));
        assert_eq!(g.state(), GrantState::Consumed);
        assert_eq!(
            g.authorize(&[7; 32], &p, "file:abc", 3),
            Err(PortalError::Consumed)
        );
    }

    #[test]
    fn revoked_and_expired_grants_do_not_resurrect() {
        let p = peer("org.lunaos.editor", 1, 123);
        let mut g = CapabilityGrant::issue([7; 32], &p, "camera:0", GrantScope::ThisSession, 1, 10)
            .unwrap();
        g.revoke();
        assert_eq!(
            g.authorize(&[7; 32], &p, "camera:0", 2),
            Err(PortalError::Revoked)
        );
        assert_eq!(g.state(), GrantState::Revoked);
        let mut e =
            CapabilityGrant::issue([8; 32], &p, "mic:0", GrantScope::ThisSession, 1, 10).unwrap();
        assert_eq!(
            e.authorize(&[8; 32], &p, "mic:0", 10),
            Err(PortalError::Expired)
        );
        assert_eq!(e.state(), GrantState::Expired);
        assert_eq!(
            e.authorize(&[8; 32], &p, "mic:0", 11),
            Err(PortalError::Expired)
        );
    }

    #[test]
    fn grant_is_bound_to_identity_resource_and_process_incarnation() {
        let p = peer("org.lunaos.editor", 1, 123);
        let mut g =
            CapabilityGrant::issue([7; 32], &p, "file:a", GrantScope::ThisSession, 1, 100).unwrap();
        assert_eq!(
            g.authorize(&[7; 32], &peer("org.lunaos.browser", 1, 123), "file:a", 2),
            Err(PortalError::WrongApplication)
        );
        assert_eq!(
            g.authorize(&[7; 32], &peer("org.lunaos.editor", 2, 123), "file:a", 2),
            Err(PortalError::WrongInstance)
        );
        assert_eq!(
            g.authorize(&[7; 32], &peer("org.lunaos.editor", 1, 999), "file:a", 2),
            Err(PortalError::WrongPeer)
        );
        assert_eq!(
            g.authorize(&[7; 32], &p, "file:b", 2),
            Err(PortalError::WrongResource)
        );
    }

    #[test]
    fn frame_parser_is_bounded_and_exact() {
        assert_eq!(
            parse_bounded_frame(&[0, 0, 0, 3, b'a', b'b', b'c']),
            Ok(&b"abc"[..])
        );
        let mut max_frame = Vec::with_capacity(4 + MAX_IPC_FRAME);
        max_frame.extend_from_slice(&(MAX_IPC_FRAME as u32).to_be_bytes());
        max_frame.resize(4 + MAX_IPC_FRAME, b'z');
        assert_eq!(
            parse_bounded_frame(&max_frame).map(|b| b.len()),
            Ok(MAX_IPC_FRAME)
        );
        assert_eq!(
            parse_bounded_frame(&[0, 1, 0, 0]),
            Err(PortalError::InvalidFrame)
        );
        assert_eq!(
            parse_bounded_frame(&[0, 1, 0, 1]),
            Err(PortalError::FrameTooLarge)
        );
        assert_eq!(
            parse_bounded_frame(&[0, 0, 0, 2, b'a']),
            Err(PortalError::InvalidFrame)
        );
    }

    #[test]
    fn epoch_revocation_invalidates_prior_grants() {
        let p = peer("org.lunaos.editor", 1, 123);
        let mut epoch = RevocationEpoch::new(1);
        let mut bound = EpochBoundGrant::issue(
            epoch,
            [9; 32],
            &p,
            "camera:0",
            GrantScope::ThisSession,
            1,
            100,
        )
        .unwrap();
        assert_eq!(bound.authorize(epoch, &[9; 32], &p, "camera:0", 2), Ok(()));
        assert_eq!(epoch.advance(), Ok(2));
        assert_eq!(
            bound.authorize(epoch, &[9; 32], &p, "camera:0", 3),
            Err(PortalError::StaleGeneration)
        );
        let mut max_epoch = RevocationEpoch::new(u64::MAX);
        assert_eq!(max_epoch.advance(), Err(PortalError::InvalidGrant));
    }

    proptest! {
        #[test]
        fn malformed_frame_lengths_never_yield_a_frame(length in 0_u32..=u32::MAX) {
            let bytes = length.to_be_bytes();
            let parsed = parse_bounded_frame(&bytes);
            prop_assert!(parsed.is_err());
        }
    }
}

#[cfg(kani)]
mod kani_proofs {
    use super::*;

    #[kani::proof]
    #[kani::unwind(40)]
    fn verify_portal_state_machine() {
        let peer = PeerIdentity {
            app_id: "app-a".into(),
            instance_id: [1; 16],
            peer_uid: 1000,
            peer_pid: 10,
            peer_start_time: 50,
        };
        let token = [7; 32];

        let mut session =
            CapabilityGrant::issue(token, &peer, "resource-x", GrantScope::ThisSession, 1, 100)
                .unwrap();
        assert_eq!(
            session.authorize(
                &token,
                &PeerIdentity {
                    app_id: "app-b".into(),
                    ..peer.clone()
                },
                "resource-x",
                2,
            ),
            Err(PortalError::WrongApplication)
        );
        assert_eq!(
            session.authorize(&token, &peer, "resource-y", 2),
            Err(PortalError::WrongResource)
        );
        session.revoke();
        assert_eq!(session.state(), GrantState::Revoked);
        assert_eq!(
            session.authorize(&token, &peer, "resource-x", 2),
            Err(PortalError::Revoked)
        );
        assert_eq!(session.state(), GrantState::Revoked);

        let mut once =
            CapabilityGrant::issue(token, &peer, "resource-x", GrantScope::Once, 1, 100).unwrap();
        assert_eq!(once.authorize(&token, &peer, "resource-x", 2), Ok(()));
        assert_eq!(once.state(), GrantState::Consumed);
        assert_eq!(
            once.authorize(&token, &peer, "resource-x", 2),
            Err(PortalError::Consumed)
        );

        let mut expired =
            CapabilityGrant::issue(token, &peer, "resource-x", GrantScope::ThisSession, 1, 2)
                .unwrap();
        assert_eq!(
            expired.authorize(&token, &peer, "resource-x", 2),
            Err(PortalError::Expired)
        );
        assert_eq!(expired.state(), GrantState::Expired);
        assert_eq!(
            expired.authorize(&token, &peer, "resource-x", 1),
            Err(PortalError::Expired)
        );
        assert_eq!(expired.state(), GrantState::Expired);
    }

    #[kani::proof]
    fn verify_revocation_epoch_monotonicity() {
        let initial: u64 = kani::any();
        let grant_gen: u64 = kani::any();
        let mut epoch = RevocationEpoch::new(initial);
        match epoch.advance() {
            Ok(next) => {
                assert!(next > initial);
                assert_eq!(epoch.current(), next);
                if grant_gen != next {
                    assert_eq!(epoch.verify(grant_gen), Err(PortalError::StaleGeneration));
                } else {
                    assert_eq!(epoch.verify(grant_gen), Ok(()));
                }
            }
            Err(PortalError::InvalidGrant) => assert_eq!(initial, u64::MAX),
            Err(_) => unreachable!(),
        }
    }
}
