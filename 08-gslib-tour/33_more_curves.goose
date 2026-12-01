// More curves: ECDSA and ECDH on P-521 and brainpoolP256r1, with
// deterministic known-answer signatures, and P-384 briefly.
//
// One `Curve` value describes each curve (`p384()`, `p521()`, `bp256()`,
// ...), and the same calls as in 05 work on all of them. The Brainpool
// curves (RFC 5639) come from Germany's BSI and are required in some
// European and government systems; P-521 is NIST's largest. ECDSA here
// takes its nonce from RFC 6979: derived from the key and the message, not
// drawn at random. A fixed key and message therefore always give the same
// signature, which is what lets the known answers below be compared byte
// for byte, and a weak random generator cannot leak the key through a
// repeated nonce (as one did for the PlayStation 3's signing key). The
// hash comes with the curve: SHA-256 on brainpoolP256r1, SHA-384 on
// P-384, SHA-512 on P-521. The P-521 vector
// is from goose-crypto's tests (made by a Python transcription of RFC 6979,
// checked with openssl); the Brainpool ones are RFC 7027's ECDH example
// and an RFC 6979 signature from the same tests.
//
//   goose run 08-gslib-tour/33_more_curves.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import crypto.bignum;
import crypto.bignum.ec;
import gslib.encoding.hex;

fn unhex(s: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if !hex::decode(out, s) { abort("bad hex in a test vector"); }
    return out;
}

fn main() {
    // P-521: a 66-byte private key, a 6-byte message, a 132-byte r || s.
    let p521 = bignum::p521();
    let sk = unhex("00255254ec005b4fd892b82dad4279f1eb77c31645cb68594c0b7fcda72d17b89c4bde9a4adc06a1c8d73e29e3011ce4e908693d27e23917235507a628acd0258532");
    let msg = unhex("675ec90222c4");
    let pk = bignum::ec_public_key(p521, sk);
    let sig = bignum::ecdsa_sign(p521, sk, msg);
    print("P-521 signature ", hex::to_str(sig[..16]), "... (", sig.len, " bytes, public key ", pk.len, ")");
    print("  known answer: ", hex::to_str(sig) == "01561a69cb94cfb0e5f21c1b2c06d01da0a1418bbc412d7fe3c11f4392c789b9de15a841cb29300e3a52475fbbbc34212b9300b7661362f505d3e9493cdc4009f41500551298a85848a62ae9657e0f7f6317c23226977c310c2d27f8c9568127e45f60ac1338ace005d62b9ed087d0d48bb7d62ace123838808745824224c4b6022cbea0");
    print("  verifies: ", bignum::ecdsa_verify(p521, pk, msg, sig), ", another message: ",
          bignum::ecdsa_verify(p521, pk, "other", sig));
    let a, apk = bignum::ec_keypair(p521);
    let s1, ok1 = bignum::ecdh_shared(p521, sk, apk);
    let s2, ok2 = bignum::ecdh_shared(p521, a, pk);
    print("  ECDH with a fresh key pair agrees: ", ok1 && ok2 && s1 == s2, " (", s1.len, "-byte secret)");

    // brainpoolP256r1, RFC 7027 A.1: A's private key and B's public key
    // (04 || x || y) give the shared x-coordinate.
    let bp = bignum::bp256();
    let da = unhex("81db1ee100150ff2ea338d708271be38300cb54241d79950f77b063039804f1d");
    let qb = unhex("048d2d688c6cf93e1160ad04cc4429117dc2c41825e1e9fca0addd34e6f1b39f7b990c57520812be512641e47034832106bc7d3e8dd0e4c7f1136d7006547cec6a");
    let z, okz = bignum::ecdh_shared(bp, da, qb);
    print("brainpoolP256r1 ECDH ", hex::to_str(z));
    print("  RFC 7027 A.1: ", okz && hex::to_str(z) == "89afc39d41d3b327814b80940b042590f96556ec91e6ae7939bce31f3a18bf2b");

    // A P-256 point is not on brainpoolP256r1, though both are 256-bit:
    // the peer's key is checked before it is used.
    let p256 = bignum::p256();
    let p256_sk, p256_pk = bignum::ec_keypair(p256);
    let zz, okzz = bignum::ecdh_shared(bp, da, p256_pk);
    print("  a P-256 public key accepted: ", okzz);

    // ECDSA over "sample", RFC 6979's message.
    let bsk = unhex("26b24e763c80b4e71a73a367934c6d172cd34e6d563ff71a1be5d514d565a5ca");
    let bpk = bignum::ec_public_key(bp, bsk);
    let bsig = bignum::ecdsa_sign(bp, bsk, "sample");
    print("brainpoolP256r1 signature ", hex::to_str(bsig[..16]), "...");
    print("  known answer: ", hex::to_str(bsig) == "5d7f116f339aa12578ac2104842b0783d9bea3065124a1467446485676dc57ee3f16bdc708473aeffcfde5fec734fd250a58068c6be5aadf0e3288ae48b95d1a");
    print("  verifies: ", bignum::ecdsa_verify(bp, bpk, "sample", bsig));

    // P-384 with a fresh key: no known answer to print, but signing the
    // same message twice still gives the same signature.
    let p384 = bignum::p384();
    let k384, pk384 = bignum::ec_keypair(p384);
    let g1 = bignum::ecdsa_sign(p384, k384, "hello");
    let g2 = bignum::ecdsa_sign(p384, k384, "hello");
    print("P-384: same signature twice ", g1 == g2, ", verifies ", bignum::ecdsa_verify(p384, pk384, "hello", g1),
          " (", g1.len, " bytes)");
}
