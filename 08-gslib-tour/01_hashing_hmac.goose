// Hashing and HMAC: one-shot and streaming digests, then a keyed MAC.
//
// The cryptography gslib is built on, goose-crypto, lives in the `bignum`
// namespace (`import crypto.bignum;`). A digest comes back as a
// fixed-size byte array (`u8[32]` for SHA-256), so it can be compared,
// sliced like any other array, and shown with gslib's `hex::to_str`
// (`print` of a byte array writes the raw bytes). Streaming hashes keep their
// state in a struct you feed piece by piece. HMAC tags are compared with
// `ct_eq_bytes`, in constant time, never with `==`, which stops at the
// first differing byte and so leaks where it was.
//
//   goose run 08-gslib-tour/01_hashing_hmac.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.6";
import crypto.bignum;
import crypto.bignum.sha256;
import crypto.bignum.sha3;
import crypto.bignum.blake2;
import crypto.bignum.hmac;
import crypto.bignum.ct;
import gslib.encoding.hex;

fn main() {
    let msg = "The quick brown fox jumps over the lazy dog";

    // One shot. These are the well-known answers for this sentence.
    let d = bignum::sha256(msg);
    print("sha256      ", hex::to_str(d));
    print("sha3-256    ", hex::to_str(bignum::sha3(256, msg)));
    print("blake2b-256 ", hex::to_str(bignum::blake2b(msg, 32)));

    // Streaming: the same digest, fed in two pieces.
    var s = bignum::sha256_init();
    bignum::sha256_update(s, msg[..10]);
    bignum::sha256_update(s, msg[10..]);
    print("streamed sha256 matches: ", bignum::sha256_final(s)[..] == d[..]);

    // HMAC-SHA256, RFC 4231 test case 2.
    let tag = bignum::hmac_sha256("Jefe", "what do ya want for nothing?");
    print("hmac-sha256 ", hex::to_str(tag));

    // Checking a tag: recompute it and compare in constant time.
    let key = "a key shared by sender and receiver";
    let sent = bignum::hmac(256, key, "transfer 100 to account 42");
    let ok = bignum::ct_eq_bytes(bignum::hmac(256, key, "transfer 100 to account 42"), sent) == 1;
    let forged = bignum::ct_eq_bytes(bignum::hmac(256, key, "transfer 900 to account 42"), sent) == 1;
    print("genuine message accepted: ", ok, ", forged one accepted: ", forged);
}
