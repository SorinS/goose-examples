// Key derivation: HKDF for secrets that are already strong, PBKDF2,
// scrypt and Argon2id for passwords, each checked against its RFC.
//
// HKDF (RFC 5869) only spreads entropy that is there: a shared secret
// from X25519, a master key. A password has little, so it goes through a
// function made slow on purpose: PBKDF2 costs time, scrypt and Argon2
// cost memory too, which is what hurts an attacker's GPUs. Argon2id is
// the one to choose today. Each takes its costs as arguments; the small
// ones here are the RFCs' test cases, not settings for real passwords.
// `hex::decode` reads the vectors and `hex::to_str` shows the results.
//
//   goose run 08-gslib-tour/29_key_derivation.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.8";
import crypto.bignum;
import crypto.bignum.hmac;
import crypto.bignum.kdf;
import crypto.bignum.argon2;
import gslib.encoding.hex;

fn unhex(s: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if !hex::decode(out, s) { abort("bad hex in a test vector"); }
    return out;
}

fn repeat(b: u8, n: i64) -> u8[>..] {
    var out: u8[>..] = [];
    for i in n { out.push(b); }
    return out;
}

fn main() {
    // HKDF-SHA256, RFC 5869 A.1: salt, input key material, info, 42 bytes.
    let okm = bignum::hkdf(256, unhex("000102030405060708090a0b0c"),
                           unhex("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b"), unhex("f0f1f2f3f4f5f6f7f8f9"), 42);
    print("hkdf     ", hex::to_str(okm));
    print("  RFC 5869 A.1: ",
          hex::to_str(okm) == "3cb25f25faacd57a90434f64d0362f2a2d2d0a90cf1a5a4c5db02d56ecc4c5bf34007208d5b887185865");

    // PBKDF2-HMAC-SHA1, RFC 6070's third case: "password", "salt", 4096
    // iterations. The first argument picks the hash by its size (160 is
    // SHA-1, 256 SHA-256). Real use: SHA-256, a random salt and 600,000
    // iterations or more.
    let pb = bignum::pbkdf2(160, "password", "salt", 4096, 20);
    print("pbkdf2   ", hex::to_str(pb));
    print("  RFC 6070: ", hex::to_str(pb) == "4b007901b765489abead49d926f721d065a429c1");

    // scrypt, RFC 7914 §12: N = 1024, r = 8, p = 16. N must be a power of
    // two; anything else comes back false.
    let sc, ok = bignum::scrypt("password", "NaCl", 1024, 8, 16, 64);
    let want = "fdbabe1c9d3472007856e7190d01e9fe7c6ad7cbc8237830e77376634b3731622eaf30d92e22a3886ff109279d9830dac727afb94a83ee6d8360cbdfa2cc0640";
    print("scrypt   ", hex::to_str(sc[..32]), "...");
    print("  RFC 7914 §12: ", ok && hex::to_str(sc) == want);
    let bad, okbad = bignum::scrypt("password", "NaCl", 1000, 8, 1, 16);
    print("  N = 1000 accepted: ", okbad);

    // Argon2id, RFC 9106 §5.3: with a secret key (a "pepper" kept out of
    // the database) and associated data; 3 passes over 32 KiB, 4 lanes.
    let tag = bignum::argon2(bignum::ARGON2ID, repeat(0x01, 32), repeat(0x02, 16), repeat(0x03, 8), repeat(0x04, 12),
                             3, 32, 4, 32);
    print("argon2id ", hex::to_str(tag));
    print("  RFC 9106 §5.3: ", hex::to_str(tag) == "0d640df58d78766c08c037a34a8b53c9d01ef0452d75b65eb52520e96b01e659");

    // The everyday form, as Go's argon2.IDKey: no pepper, no extra data.
    // Different salts give unrelated keys from one password.
    let k1 = bignum::argon2id_key("correct horse", "salt for alice!!", 1, 1024, 1, 32);
    let k2 = bignum::argon2id_key("correct horse", "salt for bob....", 1, 1024, 1, 32);
    print("same password, two salts, same key: ", k1 == k2);
}
