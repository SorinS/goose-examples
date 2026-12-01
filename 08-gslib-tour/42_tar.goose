// tar: build an archive in memory, list it, take one file out, and refuse
// an entry whose name climbs out of the target directory.
//
// A tar archive is a run of 512-byte headers, each followed by its file's
// contents padded to 512 bytes, and ends with two zero blocks. It does not
// compress; a .tar.gz is the whole archive gzipped afterwards. gslib's tar
// works on buffers: `tar_write_header` and `tar_write` append to a builder,
// `tar_each` calls a block with each header and its contents. Headers carry
// a modification time, so this program sets it (and the mode) itself: with
// fixed times the archive is the same bytes on every run.
//
// A name like "../../etc/cron.d/job" is how a hostile archive writes
// outside the folder it is extracted into. The streaming reader made with
// `tar_reader(true)` flags such names.
//
//   goose run 08-gslib-tour/42_tar.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.6";
import gslib.compress;
import gslib.compress.gzip;
import gslib.compress.tar;

let MTIME: i64 = 1800000000;   // 2027-01-15 08:00 UTC

fn add(w: compress::TarWriter&, out: u8[>..]&, kind: u8, name: const u8[:], data: const u8[:], mode: i64) {
    let h = compress::TarHeader { typeflag: kind, name: name, size: data.len, mode: mode,
                                  mtime: compress::tar_time(MTIME), uname: "goose", gname: "staff", .. };
    var e = compress::tar_write_header(w, h, out);
    if e == 0 && data.len > 0 { let n, e2 = compress::tar_write(w, data, out); e = e2; }
    guard e == 0 else { print(name, ": ", compress::error_text(e)); exit(1); }
}

fn octal(v: i64) -> u8[>..] {
    var out: u8[>..] = [];
    format_int(out, v, 8, 4, '0');
    return out;
}

fn main() {
    var w = compress::tar_writer();
    var tar: u8[>..] = [];
    add(w, tar, compress::TAR_TYPE_DIR, "notes/", "", 0x1ed);                     // 0755
    add(w, tar, compress::TAR_TYPE_REG, "notes/todo.txt", "feed the geese\nfix the fence\n", 0x1a4);   // 0644
    add(w, tar, compress::TAR_TYPE_REG, "notes/run.sh", "#!/bin/sh\necho honk\n", 0x1ed);
    guard compress::tar_close(w, tar) == 0 else { print("close failed"); exit(1); }
    var tgz: u8[>..] = [];
    guard compress::gzip_encode(tar, tgz, 9) == 0 else { print("gzip failed"); exit(1); }
    print("tar ", tar.len, " bytes (", tar.len / 512, " blocks), .tar.gz ", tgz.len, " bytes");
    print("first header's magic: ", tar[257..262]);

    // List, as `tar tvf` would; then take one file's contents.
    var todo: u8[>..] = [];
    let st = compress::tar_each(tar) { h, data =>
        var line: u8[>..] = [];
        line.push(h.typeflag);
        print(line, " ", octal(h.mode), " ", h.uname, "/", h.gname, " ", h.size, " ", h.mtime.sec, " ", h.name);
        if h.name == "notes/todo.txt" { todo.append(data); }
    };
    guard st == compress::STREAM_END else { print("listing: ", compress::error_text(st)); exit(1); }
    print("notes/todo.txt holds:\n", todo[..todo.len - 1]);

    // A hostile archive: one entry named to escape the target folder.
    var w2 = compress::tar_writer();
    var evil: u8[>..] = [];
    add(w2, evil, compress::TAR_TYPE_REG, "../../etc/cron.d/job", "* * * * * root sh\n", 0x1a4);
    compress::tar_close(w2, evil);
    var r = compress::tar_reader(true);
    var room: u8[512] = [0; 512];
    let used, made, s = compress::tar_read(r, evil, room);
    guard s == compress::TAR_HEADER else { print("no header: ", compress::error_text(s)); exit(1); }
    let h = compress::tar_header(r);
    if compress::tar_insecure_path(r) {
        print("entry ", h.name, ": insecure path, skipped");
        compress::tar_skip(r);
    } else {
        print("entry ", h.name, ": would be extracted");
    }
}
