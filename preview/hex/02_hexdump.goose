// A small hexdump -C over std's `hex` module.
//
// Teaches: hex has encode and decode and no dump of its own, since
// hexdump -C's layout is a dozen lines over encode: the offset, 16 bytes
// in two groups of eight, and the printable ones between bars. Given a
// file, this dumps that file; without one, a few bytes of its own.
//
// Needs a goose whose standard library has `hex` (aardappel/goose#445; not
// in a goose release yet):
//
//   goose run preview/hex/02_hexdump.goose
//   goose run preview/hex/02_hexdump.goose -- /bin/ls | head

import std;
import os;
import hex;

// Appends `src` as hexdump -C (and Go's hex.Dump) shows it.
fn dump(out: u8[>..]&, src: const u8[:]) {
    var off = 0;
    while off < src.len {
        let line = src[off..min(off + 16, src.len)];
        format_uint(out, off as u64, 16, 8, '0');
        out.append("  ");
        for i in 16 {
            if i < line.len {
                hex::encode(out, line[i..i + 1]);
                out.push(' ');
            } else {
                out.append("   ");
            }
            if i == 7 { out.push(' '); }
        }
        out.append(" |");
        for c in line { out.push(if c >= 0x20 && c < 0x7f { c } else { '.' }); }
        out.append("|\n");
        off += 16;
    }
}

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
    dump(out, data);
    write_stdout(out);
}
