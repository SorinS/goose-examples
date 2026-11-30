// AES-256-GCM: authenticated encryption, and what "authenticated" buys you.
//
// `aes_gcm_seal` encrypts a message and appends a 16-byte tag computed
// over the ciphertext and some associated data (a header that is sent in
// the clear but must not be altered). `aes_gcm_open` returns the plaintext
// and a bool, the usual Goose result pair: if any bit of the ciphertext,
// tag or header changed, it returns false and no plaintext. The key and
// nonce come from the OS's entropy; a nonce must never repeat under a key.
//
//   goose run 08-gslib-tour/02_aes_gcm.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.bignum;
import crypto.bignum.gcm;
import crypto.entropy;

fn main() {
    var key:   u8[32] = [0; 32];
    var nonce: u8[12] = [0; 12];
    entropy::random_bytes(key);
    entropy::random_bytes(nonce);

    let header = "record 1";
    let secret = "meet me at the usual place";
    let sealed = bignum::aes_gcm_seal(key, nonce, header, secret);
    print("plaintext ", secret.len, " bytes -> sealed ", sealed.len, " bytes (ciphertext + 16-byte tag)");

    let opened, ok = bignum::aes_gcm_open(key, nonce, header, sealed);
    print("opened: ", ok, " \"", opened, "\"");

    // Flip one bit of the ciphertext: the tag no longer matches.
    var tampered = copy(sealed);
    tampered[0] ^= 1;
    let p1, ok1 = bignum::aes_gcm_open(key, nonce, header, tampered);
    print("tampered ciphertext accepted: ", ok1, " (plaintext ", p1.len, " bytes)");

    // The header is authenticated too, though it was never encrypted.
    let p2, ok2 = bignum::aes_gcm_open(key, nonce, "record 2", sealed);
    print("changed header accepted: ", ok2);
}
