// AES Key Wrap: one key encrypting another, RFC 3394 and RFC 5649's
// padded form, checked against the RFCs, and a tampered wrap refused.
//
// Data is often encrypted under its own key (a DEK), and that key is
// stored beside the data, wrapped under a key-encryption key (KEK) that
// lives in an HSM or a key manager. Key Wrap is made for that one job: no
// nonce to manage, an integrity check built in, and an output just 8 bytes
// longer than the key. RFC 3394 (KW, as in JOSE's A256KW and CMS) takes
// keys of 16 bytes or more in multiples of 8; RFC 5649 (KWP) takes any
// length. Unwrapping returns the key and true, or nothing and false: a
// wrong KEK and a changed byte fail alike.
//
//   goose run 08-gslib-tour/31_key_wrap.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.6";
import crypto.bignum;
import crypto.bignum.keywrap;
import gslib.encoding.hex;

fn unhex(s: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if !hex::decode(out, s) { abort("bad hex in a test vector"); }
    return out;
}

fn main() {
    // RFC 3394 §4.1: a 128-bit key under a 128-bit KEK.
    let kek = unhex("000102030405060708090a0b0c0d0e0f");
    let key = unhex("00112233445566778899aabbccddeeff");
    let w1, ok1 = bignum::aes_key_wrap(kek, key);
    print("kw  ", hex::to_str(w1));
    print("  RFC 3394 §4.1: ", ok1 && hex::to_str(w1) == "1fa68b0a8112b447aef34bd8fb5a7b829d3e862371d2cfe5");

    // RFC 3394 §4.6: a 256-bit key under a 256-bit KEK.
    let kek256 = unhex("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f");
    let key256 = unhex("00112233445566778899aabbccddeeff000102030405060708090a0b0c0d0e0f");
    let w2, ok2 = bignum::aes_key_wrap(kek256, key256);
    print("kw  ", hex::to_str(w2));
    print("  RFC 3394 §4.6: ",
          ok2 && hex::to_str(w2) == "28c9f404c4b810f4cbccb35cfb87f8263f5786e2d80ed326cbc7f0e71a99f43bfb988b9b7a02dd21");

    let back, okb = bignum::aes_key_unwrap(kek256, w2);
    print("  unwrapped: ", okb && back == key256);

    // KW refuses a key that is not a multiple of 8 bytes; KWP takes it.
    // RFC 5649 §6: a 20-byte key and a 7-byte one under a 192-bit KEK.
    let kek5649 = unhex("5840df6e29b02af1ab493b705bf16ea1ae8338f4dcc176a8");
    let k20 = unhex("c37b7e6492584340bed12207808941155068f738");
    let x, okx = bignum::aes_key_wrap(kek5649, k20);
    print("kw of a 20-byte key: ", okx);
    let p1, okp1 = bignum::aes_key_wrap_pad(kek5649, k20);
    print("kwp ", hex::to_str(p1));
    print("  RFC 5649 §6, 20 bytes: ",
          okp1 && hex::to_str(p1) == "138bdeaa9b8fa7fc61f97742e72248ee5ae6ae5360d1ae6a5f54f373fa543b6a");
    let p2, okp2 = bignum::aes_key_wrap_pad(kek5649, unhex("466f7250617369"));
    print("kwp ", hex::to_str(p2));
    print("  RFC 5649 §6, 7 bytes: ", okp2 && hex::to_str(p2) == "afbeb0f07dfbf5419200f2ccb50bb24f");

    // One flipped bit in the wrapped key, or the wrong KEK: refused, and
    // no key bytes come back.
    var bad = copy(w2);
    bad[20] ^= 0x01;
    let t1, okt1 = bignum::aes_key_unwrap(kek256, bad);
    print("tampered wrap unwrapped: ", okt1, " (", t1.len, " bytes back)");
    let t2, okt2 = bignum::aes_key_unwrap(unhex("ff0102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f"), w2);
    print("wrong KEK unwrapped: ", okt2, " (", t2.len, " bytes back)");
    let t3, okt3 = bignum::aes_key_unwrap_pad(kek5649, p2[..p2.len - 1]);
    print("truncated kwp unwrapped: ", okt3);
}
