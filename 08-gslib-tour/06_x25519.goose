// X25519 key agreement: two parties reach one secret over an open channel.
//
// Each side makes a key pair and sends only its public key. Each then
// combines its own private key with the other's public key, and both get
// the same 32 bytes, which an eavesdropper who saw both public keys cannot
// compute. `x25519_shared` also returns false for a malicious low-order
// public key, which would force an all-zero "secret"; protocols must
// refuse it. The shared secret is not a key yet: run it through HKDF.
//
//   goose run 08-gslib-tour/06_x25519.goose
import std;
import gslib from "SorinS/gslib@9d0d5a486819dee9a37344e5eabf9ba6f1109973";
import gslib.crypto.bignum;
import gslib.crypto.bignum.x25519;
import gslib.crypto.bignum.hmac;
import gslib.crypto.bignum.ct;

fn main() {
    let alice_sk, alice_pk = bignum::x25519_keypair();
    let bob_sk, bob_pk = bignum::x25519_keypair();

    // They swap alice_pk and bob_pk in the open.
    let s1, ok1 = bignum::x25519_shared(alice_sk, bob_pk);
    let s2, ok2 = bignum::x25519_shared(bob_sk, alice_pk);
    print("both valid: ", ok1 && ok2);
    print("equal: ", bignum::ct_eq_bytes(s1, s2) == 1);

    // A low-order point (u = 0) as the peer's key is rejected.
    let zero: u8[32] = [0; 32];
    let bad, ok_bad = bignum::x25519_shared(alice_sk, zero);
    print("low-order peer accepted: ", ok_bad);

    // From a shared secret to a 32-byte key and a 12-byte nonce (HKDF-SHA256).
    let prk = bignum::hkdf_extract(256, "", s1);
    let key = bignum::hkdf_expand(256, prk, "example key", 32);
    let iv = bignum::hkdf_expand(256, prk, "example iv", 12);
    let prk2 = bignum::hkdf_extract(256, "", s2);
    print("derived ", key.len, "-byte key and ", iv.len, "-byte iv; bob derives the same key: ",
          bignum::hkdf_expand(256, prk2, "example key", 32) == key);
}
