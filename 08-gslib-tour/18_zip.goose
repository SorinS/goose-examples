// zip: build an archive in memory, list it, extract a file by name.
//
// Writing a zip is a small state machine: `zip_create` starts a file
// (deflated), `zip_write` gives its data in as many pieces as you like,
// `zip_close` writes the central directory. Reading starts with
// `zip_open`, which parses the directory; names are positions into the
// archive's own bytes, read with `zip_name`. `zip_extract` checks each
// file's CRC-32 and size, and takes a size limit, as gzip does.
//
//   goose run 08-gslib-tour/18_zip.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.compress;
import gslib.compress.zip;

fn check(e: i64, what: const u8[:]) {
    guard e == 0 else { abort(str(what, ": ", compress::error_text(e))); }
}

fn main() {
    var readme: u8[>..] = [];
    for i in 50 { format(readme, "Line ", i, " of the read-me file.\n"); }

    var w = compress::zip_writer();
    var zip: u8[>..] = [];
    check(compress::zip_create(w, "docs/README.txt", zip), "create");
    check(compress::zip_write(w, readme, zip), "write");
    check(compress::zip_create(w, "hello.txt", zip), "create");
    check(compress::zip_write(w, "hello, zip\n", zip), "write");
    check(compress::zip_close(w, zip), "close");
    print("archive: ", zip.len, " bytes");

    let r = compress::zip_open(zip);
    check(r.err, "open");
    for e in r.entries {
        print("  ", compress::zip_name(r, zip, e), ": ", e.uncompressed_size64, " -> ", e.compressed_size64, " bytes");
    }

    for e in r.entries {
        guard compress::zip_name(r, zip, e) == "hello.txt";
        var data: u8[>..] = [];
        check(compress::zip_extract(r, zip, e, data, 1 << 20), "extract");
        print("hello.txt says: ", trim(data));
    }
}
