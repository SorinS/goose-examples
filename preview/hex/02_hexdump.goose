// A small hexdump -C with std's `hex` module.
//
// Teaches: hex::dump appends lines of 16 bytes as hexdump -C (and Go's
// hex.Dump) shows them: the offset, the bytes in two groups of eight, and
// the printable ones between bars. Given a file, it dumps that file;
// without one, a few bytes of its own.
//
// Needs a goose with the stdlib-hex patch (not in a goose release yet):
//
//   ~/Dev/Goose/goose-hex/build/goose run preview/hex/02_hexdump.goose
//   ~/Dev/Goose/goose-hex/build/goose run preview/hex/02_hexdump.goose -- /bin/ls | head

import std;
import os;
import hex;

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
