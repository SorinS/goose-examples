// gzip: compress, decompress, and cap the output against a zip bomb.
//
// gslib's compress module has the three DEFLATE formats (raw, zlib, gzip)
// as one-call functions: the input slice, an output builder, a level 0-9.
// They return 0 or an error code (`compress::error_text` names it). A
// decoder takes a limit on what it may produce, because a few kilobytes
// of gzip can expand to gigabytes; past the limit it stops with ERR_LIMIT
// having spent no more than that.
//
//   goose run 08-gslib-tour/17_gzip.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.compress;
import gslib.compress.flate;
import gslib.compress.deflate;
import gslib.compress.gzip;

fn main() {
    var data: u8[>..] = [];
    for i in 200 { format(data, "line ", i, ": the quick brown fox jumps over the lazy dog\n"); }

    var gz: u8[>..] = [];
    let e1 = compress::gzip_encode(data, gz, 6);
    print("gzip: ", data.len, " -> ", gz.len, " bytes, magic ok ", gz[0] == 0x1f && gz[1] == 0x8b,
          ", error ", compress::error_text(e1));

    var back: u8[>..] = [];
    let e2 = compress::gzip_decode(gz, back, 1 << 20);
    print("round trip: ", compress::error_text(e2), ", same bytes ", back == data);

    // A corrupted stream fails its CRC or its structure, never silently.
    var bad = copy(gz);
    bad[bad.len / 2] ^= 0xff;
    var junk: u8[>..] = [];
    let e3 = compress::gzip_decode(bad, junk, 1 << 20);
    print("corrupted: ", e3 != 0);

    // 10 MB of zeros squeeze to a few KB; decoding is refused past 64 KiB.
    var zeros: u8[>..] = [];
    zeros.resize(10 << 20, 0);
    var bomb: u8[>..] = [];
    compress::gzip_encode(zeros, bomb, 9);
    var capped: u8[>..] = [];
    let e4 = compress::gzip_decode(bomb, capped, 65536);
    print("10 MB of zeros as ", bomb.len, " bytes of gzip; with a 64 KiB cap: ", compress::error_text(e4));
}
