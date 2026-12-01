// OpenPGP encryption: to a public key, to a passphrase, and post-quantum.
//
// An OpenPGP message is encrypted under a random session key; the session
// key is then encrypted once per way in: for each recipient's public key
// (a PKESK packet) and for a passphrase (an SKESK, its key stretched by an
// iterated S2K). Whoever has any one of them reads the message, and only
// they. The recipient here is RFC 9580's v6 sample key (Ed25519 with an
// X25519 subkey), so its fingerprints are the RFC's. A message gpg wrote
// under a passphrase, from gslib's test vectors, opens with that
// passphrase and no other. Encryptions are random, so only what comes out
// of them is printed. Last, a fresh RFC 9980 post-quantum key
// (ML-DSA-65+Ed25519, ML-KEM-768+X25519) is encrypted to and read.
// 21_openpgp shows signing.
//
//   goose run 08-gslib-tour/61_openpgp_encrypt.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.openpgp;
import gslib.openpgp.key;
import gslib.openpgp.keyring;
import gslib.openpgp.keygen;
import gslib.openpgp.message;

// RFC 9580 Appendix A.4: the v6 sample secret key (unprotected).
let SECRET = """
    -----BEGIN PGP PRIVATE KEY BLOCK-----

    xUsGY4d/4xsAAAAg+U2nu0jWCmHlZ3BqZYfQMxmZu52JGggkLq2EVD34laMAGXKB
    exK+cH6NX1hs5hNhIB00TrJmosgv3mg1ditlsLfCsQYfGwoAAABCBYJjh3/jAwsJ
    BwUVCg4IDAIWAAKbAwIeCSIhBssYbE8GCaaX5NUt+mxyKwwfHifBilZwj2Ul7Ce6
    2azJBScJAgcCAAAAAK0oIBA+LX0ifsDm185Ecds2v8lwgyU2kCcUmKfvBXbAf6rh
    RYWzuQOwEn7E/aLwIwRaLsdry0+VcallHhSu4RN6HWaEQsiPlR4zxP/TP7mhfVEe
    7XWPxtnMUMtf15OyA51YBMdLBmOHf+MZAAAAIIaTJINn+eUBXbki+PSAld2nhJh/
    LVmFsS+60WyvXkQ1AE1gCk95TUR3XFeibg/u/tVY6a//1q0NWC1X+yui3O24wpsG
    GBsKAAAALAWCY4d/4wKbDCIhBssYbE8GCaaX5NUt+mxyKwwfHifBilZwj2Ul7Ce6
    2azJAAAAAAQBIKbpGG2dWTX8j+VjFM21J0hqWlEg+bdiojWnKfA5AQpWUWtnNwDE
    M0g12vYxoWM8Y81W+bHBw805I8kWVkXU6vFOi+HWvv/ira7ofJu16NnoUkhclkUr
    k0mXubZvyl4GBg==
    -----END PGP PRIVATE KEY BLOCK-----
    """;

// gpg's message under the passphrase "test-passphrase-not-secret" (AES-128, zlib).
let GPG_SYM = "-----BEGIN PGP MESSAGE-----\n\njA0EBwMIzE/u82+U7dZg0l0Bfk8RkldQpxCHLHinOxWCavaVJdKPgwcO/Uf0ENkY\n6OZg6E26rFY5TnF6Hyc5JnWg5cJMH6+JT7q1zij8KTHXzpKEf7olXTFF6yFbGFxS\n3g5HgJ1gwL+JGLmRj9A=\n=XHzT\n-----END PGP MESSAGE-----\n";

fn must(what: const u8[:], e: i64) {
    guard e == openpgp::OK else { print(what, ": ", openpgp::error_text(e)); exit(1); }
}

// Reads `msg` with the keyring and a passphrase: the text, or the error.
fn open(kr: const openpgp::Keyring&, msg: const u8[:], pass: const u8[:]) -> u8[>..] {
    var o = openpgp::ReadOptions { .. };
    o.passphrase.append(pass);
    var m = openpgp::Message { .. };
    let e = openpgp::read_message(kr, msg, m, o);
    guard e == openpgp::OK else { return str(openpgp::error_text(e)); }
    var t: u8[>..] = "\"";  // the text on one line, its line ends as \n
    for c in m.data { if c == '\n' { t.append("\\n"); } else { t.push(c); } }
    t.push('"');
    return t;
}

fn main() {
    var bob = openpgp::Keyring { .. };
    must("A.4 key", openpgp::add_keys(bob, SECRET));
    print("RFC 9580 A.4 key ", openpgp::hex(bob.keys[0].fpr), "\n  subkey ", openpgp::hex(bob.keys[1].fpr), " (",
          openpgp::key_type_name(bob.keys[1]), ")");
    print("  A.3's fingerprints: ",
          openpgp::hex(bob.keys[0].fpr) == "CB186C4F0609A697E4D52DFA6C722B0C1F1E27C18A56708F6525EC27BAD9ACC9" &&
          openpgp::hex(bob.keys[1].fpr) == "12C83F1E706F6308FE151A417743A1F033790E93E9978488D1DB378DA9930885");

    // A sender needs only the public key.
    var pub: u8[>..] = [];
    must("export", openpgp::export_public(bob, 0, pub, true));
    var sender = openpgp::Keyring { .. };
    must("import", openpgp::add_keys(sender, pub));
    var enc: u8[>..] = [];
    must("encrypt", openpgp::encrypt(sender, [0], "", "Meet me at noon.\n", enc, openpgp::WriteOptions { .. }));
    print("to Bob's key, read by Bob:        ", open(bob, enc, ""));
    print("read with his public key only:    ", open(sender, enc, ""));
    var eve = openpgp::Keyring { .. };
    must("generate", openpgp::generate_key(eve, "Eve <eve@example.com>"));
    print("read by Eve's key:                ", open(eve, enc, ""));

    // Passphrases: gpg's message, then one of ours (a small S2K count, coded
    // 96 = 65536 bytes hashed, to keep the example quick; gpg's is 65 million).
    let none = openpgp::Keyring { .. };
    print("gpg's, right passphrase:          ", open(none, GPG_SYM, "test-passphrase-not-secret"));
    print("gpg's, wrong passphrase:          ", open(none, GPG_SYM, "guess"));
    var w = openpgp::WriteOptions { .. };
    w.s2k_coded = 96;
    var sym: u8[>..] = [];
    must("encrypt", openpgp::encrypt(none, [], "correct horse", "The safe is behind the painting.\n", sym, w));
    print("ours, right passphrase:           ", open(none, sym, "correct horse"));
    print("ours, wrong passphrase:           ", open(none, sym, "battery staple"));

    // Post-quantum: an RFC 9980 key, made for this run.
    var pq = openpgp::Keyring { .. };
    must("generate", openpgp::generate_rfc9980_key(pq, "Carol PQ <carol@example.com>", 1794000000));
    var pqe: u8[>..] = [];
    must("encrypt", openpgp::encrypt(pq, [0], "", "Harvest now, decrypt later? Not this one.\n", pqe, openpgp::WriteOptions { .. }));
    print("to ", openpgp::key_type_name(pq.keys[openpgp::encryption_key(pq, 0)]), ": ", open(pq, pqe, ""));
}
