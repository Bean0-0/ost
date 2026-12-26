// SPDX-FileCopyrightText: Copyright the OST contributors
// SPDX-License-Identifier: MIT

//! The certificates a peer presents in a call's DTLS handshake: our
//! handshake against an OpenSSL peer over local UDP sockets.

use super::*;

/// What a peer presents: its certificate and key, and the certificates it
/// sends along.
struct Peer {
    cert: X509,
    key: PKey<Private>,
    along: Vec<X509>,
}

fn fingerprint(cert: &X509) -> String {
    let digest = cert.digest(MessageDigest::sha256()).unwrap();
    let hex: Vec<String> = digest.iter().map(|b| format!("{b:02X}")).collect();
    format!("sha-256 {}", hex.join(":"))
}

/// A certificate for `name`, signed by `issuer` (its own key: self-signed).
fn certificate(name: &str, issuer: Option<(&X509, &PKey<Private>)>) -> (X509, PKey<Private>) {
    let group = EcGroup::from_curve_name(Nid::SECP384R1).unwrap();
    let key = PKey::from_ec_key(EcKey::generate(&group).unwrap()).unwrap();
    let mut subject = X509NameBuilder::new().unwrap();
    subject.append_entry_by_nid(Nid::COMMONNAME, name).unwrap();
    let subject = subject.build();
    let mut b = X509::builder().unwrap();
    b.set_version(2).unwrap();
    b.set_subject_name(&subject).unwrap();
    let (signed_by, with): (&openssl::x509::X509NameRef, &PKey<Private>) = match issuer {
        Some((c, k)) => (c.subject_name(), k),
        None => (&subject, &key),
    };
    b.set_issuer_name(signed_by).unwrap();
    b.set_pubkey(&key).unwrap();
    b.set_not_before(&Asn1Time::days_from_now(0).unwrap())
        .unwrap();
    b.set_not_after(&Asn1Time::days_from_now(1).unwrap())
        .unwrap();
    b.sign(with, MessageDigest::sha384()).unwrap();
    (b.build(), key)
}

fn self_signed() -> Peer {
    let (cert, key) = certificate("peer", None);
    Peer {
        cert,
        key,
        along: Vec::new(),
    }
}

/// A peer whose certificate a CA's intermediate signed, sending all three.
fn chain_of_three() -> Peer {
    let (root, root_key) = certificate("root", None);
    let (middle, middle_key) = certificate("middle", Some((&root, &root_key)));
    let (cert, key) = certificate("peer", Some((&middle, &middle_key)));
    Peer {
        cert,
        key,
        along: vec![middle, root],
    }
}

/// Our handshake with `peer` (None: one without a certificate) as the SDP's
/// `expected` fingerprint has it, `client`: we are the DTLS client. Our
/// stream, or why it failed.
async fn handshake(
    peer: Option<Peer>,
    expected: String,
    client: bool,
) -> Result<openssl::ssl::SslStream<DtlsIo>> {
    struct Io(std::net::UdpSocket);
    impl std::io::Read for Io {
        fn read(&mut self, buf: &mut [u8]) -> std::io::Result<usize> {
            self.0.recv(buf)
        }
    }
    impl std::io::Write for Io {
        fn write(&mut self, buf: &[u8]) -> std::io::Result<usize> {
            self.0.send(buf)
        }
        fn flush(&mut self) -> std::io::Result<()> {
            Ok(())
        }
    }
    let ours = Arc::new(UdpSocket::bind("127.0.0.1:0").await?);
    let theirs = std::net::UdpSocket::bind("127.0.0.1:0")?;
    theirs.connect(ours.local_addr()?)?;
    theirs.set_read_timeout(Some(Duration::from_secs(5)))?;
    let their_addr = theirs.local_addr()?;
    // The peer's end: refused, it ends with our alert.
    std::thread::spawn(move || {
        let mut ctx = SslContext::builder(SslMethod::dtls()).unwrap();
        if let Some(peer) = peer {
            ctx.set_certificate(&peer.cert).unwrap();
            ctx.set_private_key(&peer.key).unwrap();
            for c in peer.along {
                ctx.add_extra_chain_cert(c).unwrap();
            }
        }
        ctx.set_tlsext_use_srtp(SRTP_PROFILES).unwrap();
        ctx.set_verify(SslVerifyMode::NONE);
        let ssl = openssl::ssl::Ssl::new(&ctx.build()).unwrap();
        let _ = if client {
            ssl.accept(Io(theirs))
        } else {
            ssl.connect(Io(theirs))
        };
    });
    let (tx, rx) = std::sync::mpsc::channel();
    let reader = {
        let ours = ours.clone();
        tokio::spawn(async move {
            let mut buf = vec![0u8; 2048];
            while let Ok((n, _)) = ours.recv_from(&mut buf).await {
                if tx.send(buf[..n].to_vec()).is_err() {
                    break;
                }
            }
        })
    };
    let identity = DtlsIdentity::generate()?;
    let done = tokio::task::spawn_blocking(move || {
        dtls_handshake(
            Arc::new(MediaSocket::from(ours)),
            their_addr.into(),
            rx,
            &identity,
            &expected,
            client,
        )
    })
    .await?;
    reader.abort();
    done.map(|(_, stream)| stream)
}

#[tokio::test]
async fn a_peers_own_certificate_and_a_cas_chain_are_taken_by_fingerprint() {
    for client in [true, false] {
        for (what, peer, sent) in [
            ("self-signed", self_signed(), 1),
            ("a chain of three", chain_of_three(), 3),
        ] {
            let expected = fingerprint(&peer.cert);
            let stream = handshake(Some(peer), expected, client)
                .await
                .unwrap_or_else(|e| panic!("{what}, client {client}: {e:#}"));
            let ssl = stream.ssl();
            // (A server's list leaves the client's own certificate out.)
            assert_eq!(
                ssl.peer_cert_chain().map_or(0, |c| c.len()) + usize::from(!client),
                sent,
                "{what}, client {client}"
            );
            assert!(
                ssl.verified_chain().is_none(),
                "{what}, client {client}: the chain was looked at"
            );
        }
    }
}

#[tokio::test]
async fn another_certificate_than_the_sdp_names_is_refused() {
    for client in [true, false] {
        let expected = fingerprint(&self_signed().cert);
        let Err(e) = handshake(Some(self_signed()), expected, client).await else {
            panic!("client {client}: taken");
        };
        assert_eq!(
            e.to_string(),
            "DTLS certificate does not match the SDP fingerprint"
        );
    }
}

/// Only a DTLS client can leave its certificate out.
#[tokio::test]
async fn a_client_without_a_certificate_is_refused() {
    let expected = fingerprint(&self_signed().cert);
    let Err(e) = handshake(None, expected, false).await else {
        panic!("taken");
    };
    assert_eq!(e.to_string(), "Peer sent no DTLS certificate");
}

/// Both sides of [`MAX_CERT_LIST`], and both past what OpenSSL takes
/// whatever is set (17 KB). It refuses the list at its first piece, before
/// keeping any of it, and doesn't say why.
#[tokio::test]
async fn a_certificate_list_is_taken_up_to_the_limit_and_refused_past_it() {
    /// A peer whose list takes this many quarters of the limit.
    fn sending(quarters: usize) -> Peer {
        let mut peer = self_signed();
        let one = peer.cert.to_der().unwrap().len();
        let copies = MAX_CERT_LIST as usize * quarters / 4 / one;
        peer.along = vec![peer.cert.clone(); copies];
        peer
    }
    for client in [true, false] {
        let peer = sending(3);
        let expected = fingerprint(&peer.cert);
        if let Err(e) = handshake(Some(peer), expected, client).await {
            panic!("client {client}, below the limit: {e:#}");
        }
        let peer = sending(6);
        let expected = fingerprint(&peer.cert);
        let Err(e) = handshake(Some(peer), expected, client).await else {
            panic!("client {client}, past the limit: taken");
        };
        assert!(
            e.to_string().starts_with("DTLS handshake failed"),
            "client {client}: {e:#}"
        );
    }
}
