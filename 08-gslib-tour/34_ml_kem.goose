// ML-KEM: post-quantum key agreement (FIPS 203), with ML-KEM-768's sizes,
// a known answer, and implicit rejection of a changed ciphertext.
//
// X25519 and ECDH would fall to a large quantum computer; ML-KEM (once
// Kyber) is built on lattice problems that are not known to. It is a key
// encapsulation mechanism, not Diffie-Hellman: the receiver publishes an
// encapsulation key, the sender runs `mlkem_encaps` on it and gets a
// fresh 32-byte secret plus a ciphertext that carries it, and the receiver
// runs `mlkem_decaps` on the ciphertext to get the same secret. The
// private key is just a 64-byte seed; everything else is derived from it,
// which makes the known answer below possible: openssl's encapsulation key
// for the all-zero seed, compared through its SHA-256 (from goose-crypto's
// tests). A changed ciphertext does not fail: it decapsulates to an
// unrelated secret ("implicit rejection"), so an attacker probing the
// receiver learns nothing; the protocol notices later, when the keys
// disagree. TLS and SSH use ML-KEM-768 next to X25519 (36 shows X-Wing).
//
//   goose run 08-gslib-tour/34_ml_kem.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import crypto.bignum;
import crypto.bignum.mlkem;
import crypto.bignum.sha256;
import crypto.bignum.ct;
import gslib.encoding.hex;

fn main() {
    // k = 2, 3 or 4: ML-KEM-512, -768 (the usual choice) or -1024.
    let k = 3;
    print("ML-KEM-768: encapsulation key ", bignum::mlkem_ek_len(k), " bytes, expanded private key ",
          bignum::mlkem_dk_len(k), ", ciphertext ", bignum::mlkem_ct_len(k), ", secret 32, seed 64");

    // The known answer: keys from a fixed seed.
    let zero: u8[64] = [0; 64];
    let ek0, dk0 = bignum::mlkem_keys_from_seed(k, zero);
    print("key from the zero seed ", hex::to_str(ek0[..16]), "...");
    print("  openssl's key: ",
          hex::to_str(bignum::sha256(ek0)) == "f95c185fe5b2335d2fc938dd889c6425944acd74376b6952bf1130f720f6ba99");

    // The receiver: a fresh key pair. Only ek is sent.
    let seed, ek = bignum::mlkem_keygen(k);
    print("fresh key pair: seed ", seed.len, " bytes, ek ", ek.len, " bytes");

    // The sender: a secret, and the ciphertext that carries it.
    let ss_sender, ctext, ok = bignum::mlkem_encaps(k, ek);
    guard ok else { print("encapsulation refused a good key"); exit(1); }

    // The receiver: the same secret, from the seed and the ciphertext.
    let ss_receiver, okd = bignum::mlkem_decaps(k, seed, ctext);
    print("ciphertext ", ctext.len, " bytes; secrets equal: ",
          okd && bignum::ct_eq_bytes(ss_sender, ss_receiver) == 1);

    // One flipped bit: decaps still says ok, but the secret is another.
    var bad = copy(ctext);
    bad[100] ^= 1;
    let ss_bad, okb = bignum::mlkem_decaps(k, seed, bad);
    print("changed ciphertext: decaps ok ", okb, ", same secret ", bignum::ct_eq_bytes(ss_bad, ss_sender) == 1);
    let ss_bad2, okb2 = bignum::mlkem_decaps(k, seed, bad);
    print("  and the same wrong secret each time: ", okb2 && ss_bad == ss_bad2);

    // What is refused outright: a key or ciphertext of the wrong length.
    let x, y, okm = bignum::mlkem_encaps(k, ek[..ek.len - 1]);
    let z, okc = bignum::mlkem_decaps(k, seed, ctext[1..]);
    print("short key accepted: ", okm, ", short ciphertext accepted: ", okc);
}
