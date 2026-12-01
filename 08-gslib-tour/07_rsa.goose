// RSA: a key pair, PSS and PKCS #1 v1.5 signatures, and OAEP encryption.
//
// `rsa_generate(bits)` makes a private key; `rsa_public(key)` is the half
// you hand out. Signing returns the signature and a bool (false only if
// the key is unusable). PSS is the modern signature padding and is
// randomized; PKCS #1 v1.5 is what most certificates still use. OAEP
// encrypts a short secret, typically a symmetric key, to the public key.
// Key generation is the slow part: it searches for two large primes.
//
//   goose run 08-gslib-tour/07_rsa.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import crypto.bignum;
import crypto.bignum.rsa;

fn main() {
    let key = bignum::rsa_generate(2048);
    let pub = bignum::rsa_public(key);
    print("modulus: ", bignum::rsa_size(pub) * 8, " bits");

    let msg = "the quick brown fox";
    let sig, ok = bignum::rsa_sign_pss(key, msg);
    print("PSS: signed ", ok, ", ", sig.len, " bytes; verifies ", bignum::rsa_verify_pss(pub, msg, sig),
          ", on another message ", bignum::rsa_verify_pss(pub, "the quick brown cat", sig));

    let sig1, ok1 = bignum::rsa_sign_pkcs1(key, msg);
    print("PKCS #1 v1.5: verifies ", bignum::rsa_verify_pkcs1(pub, msg, sig1));

    let ct = bignum::rsa_encrypt_oaep(pub, "attack at dawn");
    let pt, ok2 = bignum::rsa_decrypt_oaep(key, ct);
    print("OAEP: ", ct.len, "-byte ciphertext, decrypts ", ok2, " to \"", pt, "\"");
}
