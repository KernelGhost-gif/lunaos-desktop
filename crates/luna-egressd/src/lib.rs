#![forbid(unsafe_code)]
#![deny(warnings)]

//! Default-deny destination validation. DNS resolution and socket connection are
//! deliberately separate: connect only to the concrete IPs returned for this check.

use std::fmt;
use std::net::{IpAddr, Ipv4Addr, Ipv6Addr};

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum EgressError {
    InvalidHost,
    InvalidPort,
    NotAllowlisted,
    NoAddresses,
    NonPublicAddress,
}
impl fmt::Display for EgressError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{self:?}")
    }
}
impl std::error::Error for EgressError {}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Protocol {
    Tcp,
    Udp,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct EgressRule {
    pub host: String,
    pub protocol: Protocol,
    pub ports: Vec<u16>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct ValidatedDestination {
    pub host: String,
    pub protocol: Protocol,
    pub port: u16,
    pub addresses: Vec<IpAddr>,
}

pub fn normalize_host(host: &str) -> Result<String, EgressError> {
    if host.is_empty()
        || host.len() > 253
        || !host.is_ascii()
        || host
            .bytes()
            .any(|b| b.is_ascii_control() || b == b'/' || b == b'\\' || b == b'@' || b == b'%')
    {
        return Err(EgressError::InvalidHost);
    }
    // Canonical IP literals are accepted separately from DNS labels.
    let could_be_ip = host
        .bytes()
        .all(|b| b.is_ascii_hexdigit() || b == b'.' || b == b':');
    if could_be_ip {
        if let Ok(ip) = host.parse::<IpAddr>() {
            return Ok(ip.to_string());
        }
    }
    let trimmed = host.strip_suffix('.').unwrap_or(host);
    let lowered = trimmed.to_ascii_lowercase();
    let lb = lowered.as_bytes();
    let has_double_dot = lb.windows(2).any(|w| w == b"..");
    if lb.is_empty() || lb[0] == b'.' || lb[lb.len() - 1] == b'.' || has_double_dot {
        return Err(EgressError::InvalidHost);
    }
    // Ambiguous numeric encodings (octal, hex, shortened and decimal integer IPv4) are rejected.
    let starts_hex = lb.len() >= 2 && lb[0] == b'0' && lb[1] == b'x';
    let has_dot_hex = lb.windows(3).any(|w| w == b".0x");
    let numeric_like =
        lb.iter().all(|b| b.is_ascii_digit() || *b == b'.') || starts_hex || has_dot_hex;
    if numeric_like && lowered.parse::<IpAddr>().is_err() {
        return Err(EgressError::InvalidHost);
    }
    // Validate DNS labels in a single byte pass (avoids str::pattern/memchr in Kani).
    let mut label_len = 0_usize;
    let mut last_byte = 0_u8;
    for &b in lb {
        if b == b'.' {
            if label_len == 0 || label_len > 63 || last_byte == b'-' {
                return Err(EgressError::InvalidHost);
            }
            label_len = 0;
            last_byte = b;
            continue;
        }
        if (label_len == 0 && b == b'-') || !(b.is_ascii_alphanumeric() || b == b'-') {
            return Err(EgressError::InvalidHost);
        }
        label_len += 1;
        last_byte = b;
    }
    if label_len == 0 || label_len > 63 || last_byte == b'-' {
        return Err(EgressError::InvalidHost);
    }
    Ok(lowered)
}

fn ipv4_is_public(ip: Ipv4Addr) -> bool {
    let [a, b, c, d] = ip.octets();
    if ip.is_unspecified()
        || ip.is_loopback()
        || ip.is_private()
        || ip.is_link_local()
        || ip.is_multicast()
        || ip.is_broadcast()
    {
        return false;
    }
    if a == 0
        || a >= 224
        || (a == 100 && (64..=127).contains(&b))
        || (a == 192 && b == 0 && c == 0)
        || (a == 192 && b == 0 && c == 2)
        || (a == 192 && b == 88 && c == 99)
        || (a == 198 && (b == 18 || b == 19))
        || (a == 198 && b == 51 && c == 100)
        || (a == 203 && b == 0 && c == 113)
        || (a == 255 && b == 255 && c == 255 && d == 255)
    {
        return false;
    }
    true
}

fn ipv6_is_public(ip: Ipv6Addr) -> bool {
    let octets = ip.octets();
    // IPv4-mapped IPv6 must be unwrapped and classified using IPv4 rules.
    if octets[..10].iter().all(|b| *b == 0) && octets[10] == 0xff && octets[11] == 0xff {
        return ipv4_is_public(Ipv4Addr::new(
            octets[12], octets[13], octets[14], octets[15],
        ));
    }
    // Only global unicast 2000::/3 is considered, then special-purpose ranges are removed.
    if octets[0] & 0xe0 != 0x20 {
        return false;
    }
    // NAT64 well-known prefix 64:ff9b::/96 and local-use 64:ff9b:1::/48.
    if octets[..4] == [0x00, 0x64, 0xff, 0x9b] {
        return false;
    }
    // 6to4 and Teredo embed IPv4 addresses and are not accepted by default.
    if octets[0] == 0x20 && octets[1] == 0x02 {
        return false;
    }
    if octets[0] == 0x20 && octets[1] == 0x01 && (octets[2] & 0xfe) == 0x00 {
        return false;
    }
    // Documentation prefix 2001:db8::/32.
    if octets[..4] == [0x20, 0x01, 0x0d, 0xb8] {
        return false;
    }
    // RFC 9637 expands the IPv6 documentation range to 3fff::/20.
    if octets[0] == 0x3f && octets[1] == 0xff && (octets[2] & 0xf0) == 0 {
        return false;
    }
    true
}

pub fn is_public_ip(ip: IpAddr) -> bool {
    match ip {
        IpAddr::V4(v4) => ipv4_is_public(v4),
        IpAddr::V6(v6) => ipv6_is_public(v6),
    }
}

pub fn validate_destination(
    host: &str,
    protocol: Protocol,
    port: u16,
    resolved_addresses: &[IpAddr],
    rules: &[EgressRule],
) -> Result<ValidatedDestination, EgressError> {
    if port == 0 {
        return Err(EgressError::InvalidPort);
    }
    let normalized = normalize_host(host)?;
    let allowed = rules.iter().any(|rule| {
        normalize_host(&rule.host).ok().as_deref() == Some(normalized.as_str())
            && rule.protocol == protocol
            && rule.ports.contains(&port)
    });
    if !allowed {
        return Err(EgressError::NotAllowlisted);
    }
    if resolved_addresses.is_empty() {
        return Err(EgressError::NoAddresses);
    }
    // Reject the entire DNS answer if any address is private/reserved. Never pick only the public answer.
    if resolved_addresses.iter().any(|ip| !is_public_ip(*ip)) {
        return Err(EgressError::NonPublicAddress);
    }
    let mut addresses = resolved_addresses.to_vec();
    addresses.sort();
    addresses.dedup();
    Ok(ValidatedDestination {
        host: normalized,
        protocol,
        port,
        addresses,
    })
}

pub fn audit_json(host: &str, port: u16, allowed: bool, reason: &str) -> String {
    fn escape(s: &str) -> String {
        let mut out = String::with_capacity(s.len());
        for ch in s.chars() {
            match ch {
                '"' => out.push_str("\\\""),
                '\\' => out.push_str("\\\\"),
                c if c.is_control() => out.push('?'),
                c => out.push(c),
            }
        }
        out
    }
    format!(
        "{{\"event\":\"egress_decision\",\"host\":\"{}\",\"port\":{},\"allowed\":{},\"reason\":\"{}\"}}",
        escape(host),
        port,
        allowed,
        escape(reason)
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use proptest::prelude::*;

    #[test]
    fn blocks_private_and_special_ipv4() {
        for ip in [
            "127.0.0.1",
            "10.1.2.3",
            "172.16.0.1",
            "192.168.1.1",
            "169.254.169.254",
            "0.0.0.0",
            "100.64.0.1",
            "192.0.2.1",
            "198.18.0.1",
            "224.0.0.1",
        ] {
            assert!(!is_public_ip(ip.parse().unwrap()), "{ip}");
        }
    }

    #[test]
    fn blocks_ipv6_and_embedded_ipv4() {
        for ip in [
            "::1",
            "fc00::1",
            "fe80::1",
            "::ffff:127.0.0.1",
            "::ffff:169.254.169.254",
            "64:ff9b::7f00:1",
            "2001:db8::1",
            "2002:7f00:1::1",
        ] {
            assert!(!is_public_ip(ip.parse().unwrap()), "{ip}");
        }
        assert!(is_public_ip("2606:4700:4700::1111".parse().unwrap()));
    }

    #[test]
    fn rejects_ambiguous_numeric_hosts_and_normalizes_case() {
        for h in ["0177.0.0.1", "2130706433", "0x7f000001", "127.1", ""] {
            assert!(normalize_host(h).is_err(), "{h}");
        }
        assert_eq!(normalize_host("EXAMPLE.COM.").unwrap(), "example.com");
    }

    #[test]
    fn mixed_dns_answer_fails_as_a_whole() {
        let rules = [EgressRule {
            host: "example.com".into(),
            protocol: Protocol::Tcp,
            ports: vec![443],
        }];
        let answers = [
            "93.184.216.34".parse().unwrap(),
            "127.0.0.1".parse().unwrap(),
        ];
        assert_eq!(
            validate_destination("example.com", Protocol::Tcp, 443, &answers, &rules),
            Err(EgressError::NonPublicAddress)
        );
    }

    #[test]
    fn exact_host_port_and_protocol_are_required() {
        let rules = [EgressRule {
            host: "example.com".into(),
            protocol: Protocol::Tcp,
            ports: vec![443],
        }];
        let ip = ["93.184.216.34".parse().unwrap()];
        assert!(validate_destination("example.com", Protocol::Tcp, 443, &ip, &rules).is_ok());
        assert_eq!(
            validate_destination("sub.example.com", Protocol::Tcp, 443, &ip, &rules),
            Err(EgressError::NotAllowlisted)
        );
        assert_eq!(
            validate_destination("example.com", Protocol::Tcp, 80, &ip, &rules),
            Err(EgressError::NotAllowlisted)
        );
        assert_eq!(
            validate_destination("example.com", Protocol::Udp, 443, &ip, &rules),
            Err(EgressError::NotAllowlisted)
        );
    }

    proptest! {
        #[test]
        fn all_loopback_ipv4_is_private(last in any::<u8>()) {
            prop_assert!(!is_public_ip(IpAddr::V4(Ipv4Addr::new(127,0,0,last))));
        }
    }
}

#[cfg(kani)]
mod kani_proofs {
    use super::*;

    #[kani::proof]
    #[kani::unwind(32)]
    fn verify_egress_ssrf_and_allowlist() {
        let a: u8 = kani::any();
        let b: u8 = kani::any();
        let c: u8 = kani::any();
        let d: u8 = kani::any();
        let ip = Ipv4Addr::new(a, b, c, d);
        let blocked_v4 = a == 0
            || a == 10
            || a == 127
            || a >= 224
            || (a == 100 && (64..=127).contains(&b))
            || (a == 169 && b == 254)
            || (a == 172 && (16..=31).contains(&b))
            || (a == 192 && b == 0 && (c == 0 || c == 2))
            || (a == 192 && b == 88 && c == 99)
            || (a == 192 && b == 168)
            || (a == 198 && (b == 18 || b == 19))
            || (a == 198 && b == 51 && c == 100)
            || (a == 203 && b == 0 && c == 113);
        if blocked_v4 {
            assert!(!ipv4_is_public(ip));
        }

        let mapped = Ipv6Addr::new(
            0,
            0,
            0,
            0,
            0,
            0xffff,
            u16::from_be_bytes([a, b]),
            u16::from_be_bytes([c, d]),
        );
        if blocked_v4 {
            assert!(!ipv6_is_public(mapped));
        }

        let allowed_rule = [EgressRule {
            host: "allowed.example".to_owned(),
            protocol: Protocol::Tcp,
            ports: vec![443],
        }];
        let public_address = [IpAddr::V4(Ipv4Addr::new(93, 184, 216, 34))];
        let requested_port: u16 = kani::any();
        if requested_port == 0 {
            assert_eq!(
                validate_destination(
                    "allowed.example",
                    Protocol::Tcp,
                    requested_port,
                    &public_address,
                    &allowed_rule,
                ),
                Err(EgressError::InvalidPort)
            );
        } else if requested_port != 443 {
            assert_eq!(
                validate_destination(
                    "allowed.example",
                    Protocol::Tcp,
                    requested_port,
                    &public_address,
                    &allowed_rule,
                ),
                Err(EgressError::NotAllowlisted)
            );
        }
        assert_eq!(
            validate_destination(
                "unlisted.example",
                Protocol::Tcp,
                443,
                &public_address,
                &allowed_rule,
            ),
            Err(EgressError::NotAllowlisted)
        );
    }
}
