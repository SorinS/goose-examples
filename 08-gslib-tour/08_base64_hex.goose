// Base64, base64url, hex and PEM: turning bytes into text and back.
//
// Every encoder appends to a `u8[>..]` builder you pass in, and every
// decoder returns whether its input was valid, so bad input is a value,
// not a crash. Standard base64 is in Goose's stdlib (`base64::`);
// base64url without padding, as JOSE and WebAuthn use it, is in gslib's
// `jwx`; PEM (base64 between BEGIN/END lines) is in gslib's `asn1`. Hex is
// short enough to write yourself, with `format_uint` and `ascii::hex_value`.
//
//   goose run 08-gslib-tour/08_base64_hex.goose
import std;
import base64;
import gslib from "SorinS/gslib@9d0d5a486819dee9a37344e5eabf9ba6f1109973";
import gslib.jwx;
import gslib.encoding.asn1;

fn hex(b: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    for x in b { format_uint(out, x, 16, 2, '0'); }
    return out;
}

fn unhex(s: const u8[:]) -> u8[>..], bool {
    var out: u8[>..] = [];
    if s.len % 2 != 0 { return out, false; }
    for i in s.len / 2 {
        let hi = ascii::hex_value(s[2 * i]);
        let lo = ascii::hex_value(s[2 * i + 1]);
        if hi < 0 || lo < 0 { return out, false; }
        out.push((hi * 16 + lo) as u8);
    }
    return out, true;
}

fn main() {
    let data: u8[6] = [0xfb, 0xff, 0x00, 'g', 'o', 0x3e];

    let h = hex(data);
    let back, ok = unhex(h);
    print("hex        ", h, " -> back ", ok && back == data);
    let none, bad = unhex("zz");
    print("hex \"zz\"   valid ", bad);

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
