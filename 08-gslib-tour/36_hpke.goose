// HPKE: public-key encryption to a recipient's key (RFC 9180), checked
// against RFC 9180's A.1, then the post-quantum X-Wing in one shot.
//
// HPKE is how TLS's Encrypted Client Hello, MLS and Oblivious HTTP encrypt
// to someone's public key. A suite names three parts: a KEM (here X25519)
// makes a fresh shared secret plus an "encapsulated key" `enc` to send,
// a KDF (HKDF-SHA256) turns it into keys, and an AEAD (AES-128-GCM)
// encrypts. The sender sets up a context once and seals several messages
// in order (each gets the next nonce); the recipient sets up its own
// context from `enc` and opens them in the same order. Both can also
// export more secrets. The `info` string binds both sides to one
// application. `hpke_sender_with` takes the sender's randomness instead
// of drawing it, which is only for tests like this one: with RFC 9180's
// fixed key material every byte is predictable. Hybrid KEMs such as X-Wing
// (ML-KEM-768 with X25519) stay secure if either half does, and plug into
// the same calls.
//
//   goose run 08-gslib-tour/36_hpke.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.8";
import crypto.bignum;
import crypto.bignum.hpke;
import gslib.encoding.hex;

fn unhex(s: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if !hex::decode(out, s) { abort("bad hex in a test vector"); }
    return out;
}

fn main() {
    let kem = bignum::HPKE_DHKEM_X25519;
    let kdf = bignum::HPKE_HKDF_SHA256;
    let aead = bignum::HPKE_AES128GCM;
    let info = "Ode on a Grecian Urn";

    // RFC 9180 A.1: the recipient's key pair from fixed key material.
    let sk, pk = bignum::hpke_derive_key_pair(kem, unhex("6db9df30aa07dd42ee5e8181afdb977e538f5e1fec8a06223f33f7013e525037"));
    print("recipient public key ", hex::to_str(pk));
    print("  RFC 9180 A.1: ", hex::to_str(pk) == "3948cfe0ad1ddb695d780e59077195da6c56506b027329794ab02bca80815c4d");

    // The sender, with the RFC's ephemeral key material.
    var enc, sender, ok = bignum::hpke_sender_with(kem, kdf, aead, pk, info,
        unhex("7268600d403fce431561aef583ee1613527cff655c1343f29812e66706df3234"));
    guard ok else { print("sender setup failed"); exit(1); }
    print("enc ", hex::to_str(enc));
    print("  RFC 9180 A.1: ", hex::to_str(enc) == "37fda3567bdbd628e88668c3c8d7e97d1d1253b6d4ea6d44c150f741f1bf4431");

    let pt = "Beauty is truth, truth beauty";
    let c0, ok0 = bignum::hpke_seal(sender, "Count-0", pt);
    let c1, ok1 = bignum::hpke_seal(sender, "Count-1", pt);
    print("seal 0 ", hex::to_str(c0[..16]), "...");
    print("  RFC 9180 A.1: ", ok0 && hex::to_str(c0) == "f938558b5d72f1a23810b4be2ab4f84331acc02fc97babc53a52ae8218a355a96d8770ac83d07bea87e13c512a");
    print("seal 1, same plaintext, next nonce ", hex::to_str(c1[..16]), "...");
    print("  RFC 9180 A.1: ", ok1 && hex::to_str(c1) == "af2d7e9ac9ae7e270f46ba1f975be53c09f8d875bdc8535458c2494e8a6eab251c03d0c22a56b8ca42c2063b84");

    // The recipient opens them in order; out of order fails.
    var recipient, okr = bignum::hpke_recipient(kem, kdf, aead, sk, enc, info);
    guard okr else { print("recipient setup failed"); exit(1); }
    let early, oke = bignum::hpke_open(recipient, "Count-1", c1);
    print("open seal 1 first: ", oke);
    let p0, okp0 = bignum::hpke_open(recipient, "Count-0", c0);
    let p1, okp1 = bignum::hpke_open(recipient, "Count-1", c1);
    print("open in order: ", okp0 && okp1, " \"", p1, "\"");

    // Both sides export the same secret.
    let xs, oks = bignum::hpke_export(sender, "TestContext", 32);
    let xr, okx = bignum::hpke_export(recipient, "TestContext", 32);
    print("export ", hex::to_str(xs));
    print("  RFC 9180 A.1: ", oks && hex::to_str(xs) == "e9e43065102c3836401bed8c3c3c75ae46be1639869391d62c61f1ec7af54931");
    print("  recipient's equal: ", okx && xs == xr);

    // Another info string, another application: the keys differ.
    var other, okw = bignum::hpke_recipient(kem, kdf, aead, sk, enc, "another app");
    let pw, okpw = bignum::hpke_open(other, "Count-0", c0);
    print("opened under another info: ", okpw);

    // X-Wing with fresh keys, single shot: enc and ciphertext together.
    let xwing = bignum::HPKE_MLKEM768_X25519;
    let qsk, qpk = bignum::hpke_keygen(xwing);
    let sealed, okq = bignum::hpke_seal_once(xwing, kdf, aead, qpk, info, "quantum-safe note");
    let opened, oko = bignum::hpke_open_once(xwing, kdf, aead, qsk, info, sealed);
    print("X-Wing: public key ", qpk.len, " bytes, sealed ", sealed.len, " bytes, opened ", okq && oko, " \"", opened,
          "\"");
}
