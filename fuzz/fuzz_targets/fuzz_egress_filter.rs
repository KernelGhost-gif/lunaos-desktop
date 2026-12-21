#![no_main]
use libfuzzer_sys::fuzz_target;
use luna_egressd::{is_public_ip, normalize_host, validate_destination, EgressError, EgressRule, Protocol};
use std::net::IpAddr;

fuzz_target!(|data: &[u8]| {
    let host_bytes = &data[..data.len().min(253)];
    if let Ok(host) = std::str::from_utf8(host_bytes) {
        let normalized = normalize_host(host);
        let addresses = if let Ok(ip) = host.parse::<IpAddr>() { vec![ip] } else { vec!["93.184.216.34".parse().unwrap()] };
        let rules = vec![EgressRule { host: host.to_owned(), protocol: Protocol::Tcp, ports: vec![443] }];
        let result = validate_destination(host, Protocol::Tcp, 443, &addresses, &rules);
        if let Ok(destination) = result {
            assert!(addresses.iter().all(|ip| is_public_ip(*ip)));
            assert_eq!(destination.port, 443);
            assert_eq!(destination.protocol, Protocol::Tcp);
            assert_eq!(destination.host, normalized.expect("successful validation normalized host"));
            assert!(destination.addresses.iter().all(|ip| is_public_ip(*ip)));
        }
        if let Some(text) = host.strip_prefix("::ffff:") {
            if let Ok(v4) = text.parse::<std::net::Ipv4Addr>() {
                if !is_public_ip(IpAddr::V4(v4)) {
                    assert_eq!(validate_destination(host, Protocol::Tcp, 443, &addresses, &rules), Err(EgressError::NonPublicAddress));
                }
            }
        }
    }
});
