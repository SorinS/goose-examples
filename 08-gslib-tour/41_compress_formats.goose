// Compression formats: one text through raw DEFLATE, zlib, bzip2 and xz,
// the checksums they carry, and damage each one catches.
//
// The formats trade speed for size. DEFLATE (raw in zip and PNG, wrapped
// as zlib with an Adler-32 or as gzip with a CRC-32) is quick and
// everywhere; bzip2 sorts blocks of text (Burrows-Wheeler) and packs
// prose tighter; xz (LZMA2, with a CRC-64) is slowest to write and
// smallest. In gslib each is `X_encode(data, out, level)` and
// `X_decode(data, out, limit)`, returning 0 or a negative code that
// `compress::error_text` names. Encoders are deterministic, so the sizes
// printed here are the same on every run.
//
//   goose run 08-gslib-tour/41_compress_formats.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import gslib.compress;
import gslib.compress.flate;
import gslib.compress.deflate;
import gslib.compress.zlib;
import gslib.compress.bzip2;
import gslib.compress.xz;     // the xz reader
import gslib.compress.lzma;   // the xz (LZMA2) writer

fn hex(v: u64, digits: i64) -> u8[>..] {
    var out: u8[>..] = [];
    format_uint(out, v, 16, digits, '0');
    return out;
}

fn main() {
    var text: u8[>..] = [];
    let words = ["goose ", "gander ", "gosling ", "flock ", "pond ", "feather\n"];
    var r = rng { 2026 };   // a fixed seed: the same "random" text every run
    while text.len < 50000 { text.append(words[r.rand_int(words.len)]); }

    var raw: u8[>..] = [];
    var z:   u8[>..] = [];
    var bz:  u8[>..] = [];
    var x:   u8[>..] = [];
    guard compress::deflate_encode(text, raw, 9) == 0 && compress::zlib_encode(text, z, 9) == 0
          && compress::bzip2_encode(text, bz, 9) == 0 && compress::xz_encode(text, x, 6) == 0
    else { print("an encoder failed"); exit(1); }

    // Decoders take a limit on what they may produce (a bomb stops there).
    var b1: u8[>..] = [];
    var b2: u8[>..] = [];
    var b3: u8[>..] = [];
    var b4: u8[>..] = [];
    let e1 = compress::inflate_decode(raw, b1, 1 << 20);
    let e2 = compress::zlib_decode(z, b2, 1 << 20);
    let e3 = compress::bzip2_decode(bz, b3, 1 << 20);
    let e4 = compress::xz_decode(x, b4, 1 << 20);
    print("text:    ", text.len, " bytes");
    print("deflate: ", raw.len, " bytes, round trip ", e1 == 0 && b1 == text);
    print("zlib:    ", z.len, " bytes, round trip ", e2 == 0 && b2 == text);
    print("bzip2:   ", bz.len, " bytes, round trip ", e3 == 0 && b3 == text);
    print("xz:      ", x.len, " bytes, round trip ", e4 == 0 && b4 == text);

    // The checksums, at their standard check values (gslib's tests).
    let c32 = compress::crc32("123456789");
    let a32 = compress::adler32("Wikipedia");
    let c64 = compress::crc64("123456789");
    print("crc32(\"123456789\")  ", hex(c32, 8), " check ", c32 == 0xcbf43926);
    print("adler32(\"Wikipedia\") ", hex(a32, 8), " check ", a32 == 0x11e60398);
    print("crc64(\"123456789\")  ", hex(c64, 16), " check ", c64 == 0x995dc9bbdf1939fa);

    // zlib ends with the Adler-32 of the text, big-endian.
    print("zlib trailer is adler32(text): ", compress::get_be32(z, z.len - 4) == compress::adler32(text));

    // Damage: a changed trailer, a flipped byte inside, a cut-off end.
    var bad = copy(z);
    bad[bad.len - 1] ^= 1;
    var junk: u8[>..] = [];
    print("zlib, trailer changed:    ", compress::error_text(compress::zlib_decode(bad, junk, 1 << 20)));
    bad = copy(bz);
    bad[bad.len / 2] ^= 0x55;
    junk.clear();
    print("bzip2, a byte flipped:    ", compress::error_text(compress::bzip2_decode(bad, junk, 1 << 20)));
    junk.clear();
    print("xz, last 10 bytes cut:    ", compress::error_text(compress::xz_decode(x[..x.len - 10], junk, 1 << 20)));
    junk.clear();
    print("xz read as bzip2:         ", compress::error_text(compress::bzip2_decode(x, junk, 1 << 20)));
}
