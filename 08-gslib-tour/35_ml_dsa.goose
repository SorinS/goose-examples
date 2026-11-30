// ML-DSA and SLH-DSA: post-quantum signatures (FIPS 204 and FIPS 205),
// their sizes, a known answer, contexts, and refusals.
//
// ML-DSA (once Dilithium) is the lattice-based signature meant to replace
// ECDSA and Ed25519 once quantum computers threaten them. Its private key
// is a 32-byte seed, but public keys and signatures are large: about 2 KB
// and 3.3 KB for ML-DSA-65, against 32 and 64 bytes for Ed25519. Signing
// is "hedged" by default (fresh randomness mixed in, so two signatures of
// one message differ); `mldsa_sign_deterministic` leaves it out, which
// is what makes the known answer below repeatable: openssl's public key
// and signature for a fixed seed, compared through their SHA-256 (from
// goose-crypto's tests). A context string (up to 255 bytes) binds a
// signature to one use. SLH-DSA (once SPHINCS+) rests on nothing but a hash
// function, the most conservative choice, and pays for it in size and
// speed; the "f" (fast) sets sign in a fraction of a second, the "s"
// (small) ones take seconds.
//
//   goose run 08-gslib-tour/35_ml_dsa.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.bignum;
import crypto.bignum.mldsa;
import crypto.bignum.slhdsa;
import crypto.bignum.sha256;
import gslib.encoding.hex;

fn unhex(s: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if !hex::decode(out, s) { abort("bad hex in a test vector"); }
    return out;
}

fn main() {
    // The set is 44, 65 or 87; ML-DSA-65 is the middle one.
    let set = 65;
    print("ML-DSA-65: seed 32 bytes, public key ", bignum::mldsa_pk_len(set), ", signature ",
          bignum::mldsa_sig_len(set));

    // Known answer: the key from a seed, a deterministic signature of the
    // one-byte message 0xec under the one-byte context 0xe1.
    let kseed = unhex("e6000a12e4d9dc0dbf59978fdbfc74d2c06a8e3b8cb934d79d6dc0a0efc83a94");
    let kpk = bignum::mldsa_public_key(set, kseed);
    print("  openssl's public key: ",
          hex::to_str(bignum::sha256(kpk)) == "0968e75c93eb7a9fb3f44bf138b2ffffca2b5213f1359b6e5ebce67080d55c05");
    let ksig = bignum::mldsa_sign_deterministic(set, kseed, unhex("ec"), unhex("e1"));
    print("  signature ", hex::to_str(ksig[..16]), "...");
    print("  openssl's signature: ",
          hex::to_str(bignum::sha256(ksig)) == "806232ccb44ff8779997927f91c0c97780732100200edf9c66d70a6459b1d7ec");

    // A fresh key pair and hedged signatures: two differ, both verify.
    let seed, pk = bignum::mldsa_keygen(set);
    let msg = "release v1.4.2";
    let s1 = bignum::mldsa_sign(set, seed, msg);
    let s2 = bignum::mldsa_sign(set, seed, msg);
    print("hedged: signatures differ ", s1 != s2, ", both verify ",
          bignum::mldsa_verify(set, pk, msg, s1) && bignum::mldsa_verify(set, pk, msg, s2));
    print("  another message verifies: ", bignum::mldsa_verify(set, pk, "release v1.4.3", s1));

    // A context separates uses of one key.
    let sc = bignum::mldsa_sign(set, seed, msg, "firmware");
    print("  context \"firmware\": verifies ", bignum::mldsa_verify(set, pk, msg, sc, "firmware"), ", as \"email\" ",
          bignum::mldsa_verify(set, pk, msg, sc, "email"), ", with none ", bignum::mldsa_verify(set, pk, msg, sc));

    // SLH-DSA with a fast set: one signature, verified and refused.
    let sset = bignum::SLHDSA_SHA2_128F;
    let ssk, spk = bignum::slhdsa_keygen(sset);
    let ssig = bignum::slhdsa_sign(sset, ssk, msg);
    print(bignum::slhdsa_name(sset), ": public key ", spk.len, " bytes, signature ", ssig.len);
    print("  verifies ", bignum::slhdsa_verify(sset, spk, msg, ssig), ", another message ",
          bignum::slhdsa_verify(sset, spk, "release v1.4.3", ssig));
    let small = bignum::SLHDSA_SHA2_128S;
    print(bignum::slhdsa_name(small), ": signature ", bignum::slhdsa_sig_len(small), " bytes, slower to make");
}
