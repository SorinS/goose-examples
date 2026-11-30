// Ed25519 signatures: sign with the private key, verify with the public one.
//
// A key pair comes back as two results, `seed, pk`: the 32-byte private
// seed and the 32-byte public key. A signature is 64 bytes. Verifying
// returns a plain bool; any change to the message, the signature or the
// key makes it false. Ed25519 is deterministic: signing the same message
// with the same key gives the same signature, so no random nonce can be
// botched.
//
//   goose run 08-gslib-tour/04_ed25519.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.bignum;
import crypto.bignum.ed25519;

fn main() {
    let seed, pk = bignum::ed25519_keypair();
    let msg = "release v1.2.3, sha256 d7a8fbb3...";
    let sig = bignum::ed25519_sign(seed, msg);
    print("public key ", pk.len, " bytes, signature ", sig.len, " bytes");

    print("verifies: ", bignum::ed25519_verify(pk, msg, sig));
    print("on another message: ", bignum::ed25519_verify(pk, "release v1.2.4, sha256 d7a8fbb3...", sig));

    var bent = sig;              // a fixed-size array: this is a copy
    bent[10] ^= 0x40;
    print("bent signature: ", bignum::ed25519_verify(pk, msg, bent));

    let other_seed, other_pk = bignum::ed25519_keypair();
    print("someone else's key: ", bignum::ed25519_verify(other_pk, msg, sig));

    print("deterministic: ", bignum::ed25519_sign(seed, msg) == sig);
}
