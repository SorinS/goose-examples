// A hexdump -C in a dozen lines, over gslib's `hex::dump`.
//
// Teaches: hex::dump appends bytes in hexdump -C's layout (as Go's
// hex.Dump): the offset, 16 bytes in two groups of eight, and the printable
// ones between bars. Given a file, this dumps that file; without one, a
// few bytes of its own.
//
//   goose run 08-gslib-tour/75_hexdump.goose
//   goose run 08-gslib-tour/75_hexdump.goose -- /bin/ls | head

import std;
import os;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.encoding.hex;

fn main() {
    var data: u8[>..] = [];
    if arg_count() > 1 {
        var path: u8[>..] = [];
        arg(1, path);
        if !read_file(path, data) { abort(str("cannot read ", path)); }
    } else {
        data.append("Goose, Byte by Byte\n\x00\x01\x7f\x80\xff tab\there");
    }
    var out: u8[>..] = [];
    hex::dump(out, data);
    write_stdout(out);
}
