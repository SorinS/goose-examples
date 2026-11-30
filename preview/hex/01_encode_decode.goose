// Hex text with std's `hex` module: bytes to digits and back.
//
// Teaches: encode appends two digits per byte to a builder, as base64's
// encode does; encode_upper the same in capitals; to_str returns a fresh
// string; decode reads either case and returns whether the text was hex,
// leaving the builder as it was when it wasn't. Printing a u8 array writes
// its raw bytes, so a digest or a key is printed through hex.
//
// Needs a goose with the stdlib-hex patch (not in a goose release yet):
//
//   ~/Dev/Goose/goose-hex/build/goose run preview/hex/01_encode_decode.goose

import std;
import hex;

fn main() {
    let bytes = "Goose\x00\x7f\xff";

    var text: u8[>..] = [];
    hex::encode(text, bytes);
    print("encode       ", text);                    // 476f6f7365007fff
    text.clear();
    hex::encode_upper(text, bytes);
    print("encode_upper ", text);                    // 476F6F7365007FFF
    print("to_str       ", hex::to_str("hi"));       // 6869

    // encode appends: here after a label already in the builder.
    var line: u8[>..] = [];
    line.append("id=");
    hex::encode(line, "\x01\x02\xab");
    print(line);                                     // id=0102ab

    // decode takes either case, and mixed.
    var back: u8[>..] = [];
    let ok = hex::decode(back, "476F6f7365");
    print("decode       ", ok, " ", back);           // true Goose

    // Anything but pairs of digits is refused, and the builder keeps what
    // it had: no half-decoded bytes to clean up.
    for bad in ["476", "47 6f", "0x47", "47:6f", "4g"] {
        var out: u8[>..] = [];
        out.append("kept");
        let good = hex::decode(out, bad);
        print("decode \"", bad, "\" ", good, " ", out);
    }

    // One digit's value, or hex::INVALID.
    print("value 'c' ", hex::value('c'), ", 'z' ", hex::value('z'), " (INVALID is ", hex::INVALID, ")");
}
