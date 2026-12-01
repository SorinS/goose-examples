// Base64, base64url, hex and PEM: turning bytes into text and back.
//
// Every encoder appends to a `u8[>..]` builder you pass in, and every
// decoder returns whether its input was valid, so bad input is a value,
// not a crash. Standard base64 is in Goose's stdlib (`base64::`);
// base64url without padding, as JOSE and WebAuthn use it, is in gslib's
// `jwx`; PEM (base64 between BEGIN/END lines) is in goose-crypto's `asn1`; hex
// is gslib's `hex`, as Go's encoding/hex: lowercase or uppercase, a
// constant-time encoder for secrets, a strict decoder, and `hexdump -C`'s
// layout. `print` of a `u8` array writes the raw bytes, so show bytes as
// hex.
//
//   goose run 08-gslib-tour/08_base64_hex.goose
import std;
import base64;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.jwx;
import crypto.asn1;
import gslib.encoding.hex;

fn main() {
    let data: u8[6] = [0xfb, 0xff, 0x00, 'g', 'o', 0x3e];

    let h = hex::to_str(data);
    var back: u8[>..] = [];
    print("hex        ", h, " -> back ", hex::decode(back, h) && back == data);
    var upper: u8[>..] = [];
    hex::encode_upper(upper, data);
    var key: u8[>..] = [];
    hex::encode_ct(key, data);              // for keys: no table lookups chosen by the bytes
    print("HEX        ", upper, ", constant-time ", key);
    var none: u8[>..] = [];
    print("hex \"zz\"   valid ", hex::decode(none, "zz"), ", \"0xab\" valid ", hex::decode(none, "0xab"));
    var dump: u8[>..] = [];
    hex::dump(dump, "bytes as hexdump -C shows them");
    print(trim(dump));

    var b64: u8[>..] = [];
    base64::encode(b64, data);
    var dec: u8[>..] = [];
    print("base64     ", b64, " -> back ", base64::decode(dec, b64) && dec == data);
    var junk: u8[>..] = [];
    print("base64 \"a!\" valid ", base64::decode(junk, "a!"));

    // URL-safe alphabet ('-' and '_' for '+' and '/'), no '=' padding.
    let url = jwx::b64_encode(data);
    let ub, uok = jwx::b64_decode(url);
    print("base64url  ", url, " -> back ", uok && ub == data);

    // PEM wraps base64 in labelled lines; pem_decode finds every block.
    var pem: u8[>..] = [];
    asn1::pem_encode(pem, "EXAMPLE DATA", data);
    print(trim(pem));
    let blocks, pok = asn1::pem_decode(pem, "EXAMPLE DATA");
    print("PEM blocks ", blocks.len, ", valid ", pok);
}
