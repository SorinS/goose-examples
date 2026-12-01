// ECDSA on P-256: curves as values, and signatures in DER for the wire.
//
// The NIST curves are described by a `Curve` value (`bignum::p256()`,
// `p384()`, `p521()`) that every operation takes first, so one function
// serves all three. A signature is the pair (r, s); protocols such as TLS
// and X.509 carry it DER-encoded, which `ecdsa_sig_to_der` produces and
// `ecdsa_sig_from_der` reads back. The same key pair also does ECDH.
//
//   goose run 08-gslib-tour/05_ecdsa_p256.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.6";
import crypto.bignum;
import crypto.bignum.ec;

fn demo(name: const u8[:], c: const bignum::Curve&) {
    let sk, pk = bignum::ec_keypair(c);
    let sig = bignum::ecdsa_sign(c, sk, "hello");
    print(name, ": verifies ", bignum::ecdsa_verify(c, pk, "hello", sig),
          ", on another message ", bignum::ecdsa_verify(c, pk, "hellO", sig));

    // To DER and back, as a certificate or a TLS handshake carries it.
    let der = bignum::ecdsa_sig_to_der(sig);
    let back, ok = bignum::ecdsa_sig_from_der(c, der);
    print(name, ": DER is a SEQUENCE ", der[0] == 0x30, ", read back ", ok,
          ", still verifies ", ok && bignum::ecdsa_verify(c, pk, "hello", back));

    // ECDH with a second key pair: both sides reach the same secret.
    let sk2, pk2 = bignum::ec_keypair(c);
    let s1, ok1 = bignum::ecdh_shared(c, sk, pk2);
    let s2, ok2 = bignum::ecdh_shared(c, sk2, pk);
    print(name, ": ECDH secrets equal ", ok1 && ok2 && s1 == s2);
}

fn main() {
    let p256 = bignum::p256();
    let p384 = bignum::p384();
    demo("P-256", p256);
    demo("P-384", p384);
}
