// Digests and keys as hex: std's `hex` with goose-crypto's SHA-256.
//
// Teaches: show a SHA-256 digest with hex::encode and check it against a
// published value by decoding that; read a key from hex text and show it
// back; refuse a key with a digit missing.
//
// Needs a goose whose standard library has `hex` (aardappel/goose#445; not
// in a goose release yet):
//
//   goose run preview/hex/03_digest_and_key.goose

import std;
import hex;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import crypto.bignum;
import crypto.bignum.sha256;

// FIPS 180-2's SHA-256("abc").
let ABC = "BA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD";

fn main() {
    let d = bignum::sha256("abc");
    var text: u8[>..] = [];
    hex::encode(text, d);
    print("sha256(abc) ", text);

    // Compare bytes, not text: decode the published hex (it is uppercase)
    // and compare the digests.
    var want: u8[>..] = [];
    if !hex::decode(want, ABC) { abort("not hex"); }
    print("matches FIPS 180-2: ", want == d[..]);

    // A 128-bit key from configuration text, shown back.
    var key: u8[>..] = [];
    let ok = hex::decode(key, "000102030405060708090a0b0c0d0e0f");
    var shown: u8[>..] = [];
    hex::encode(shown, key);
    print("key ", ok, " ", key.len, " bytes: ", shown);

    // The wrong number of digits is refused.
    var short: u8[>..] = [];
    print("odd length: ", hex::decode(short, "0001020"), " ", short.len, " bytes");
}
