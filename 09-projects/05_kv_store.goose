// A mini key-value store with file persistence. It combines a root struct
// owning two growable parts (the records and a dictionary index), an
// append-only log replayed at start-up, snapshots written with
// to_bytes/write_file_atomic and read back with the verifying from_bytes,
// a checksum for integrity, and a small command line.
//
//   goose run 09-projects/05_kv_store.goose                 the self-test
//   goose build -o build/kv 09-projects/05_kv_store.goose
//   ./build/kv set city Paris; ./build/kv get city; ./build/kv list
//   ./build/kv del city; ./build/kv compact
//
// The files are kv.snapshot and kv.log in the current directory. Every
// change is appended to the log before the command returns; `compact`
// writes the whole store as a new snapshot and empties the log.

import std;
import os;
import dictionary;

let SNAPSHOT = "kv.snapshot";
let LOG = "kv.log";

// A record is fixed-size (two limited strings), so the records can be
// indexed, removed with swap_remove, and saved as one block of bytes.
struct Pair { key: u8[..32], value: u8[..64] }

// The store. A root struct may own several growable fields; an ordinary
// struct could own only one, as its last field.
root struct Store {
    pairs:     Pair[>..<]                = [],
    index:     dictionary<u8[..32], i64> = dictionary<u8[..32], i64> {}, // key -> position in pairs
    replaying: bool                      = false,                     // true while reading the log
}

// FNV-1a: unsigned arithmetic wraps by definition, which is what a hash wants.
fn fnv1a(data: const u8[:]) -> u64 {
    var h: u64 = 14695981039346656037;
    for c in data { h = (h ^ c) * 1099511628211; }
    return h;
}

fn valid(text: const u8[:], cap: i64) -> bool {
    if text.len == 0 || text.len > cap { return false; }
    for c in text {
        if c == '\t' || c == '\n' { return false; }
    }
    return true;
}

fn log_change(s: Store&, line: const u8[:]) {
    if s.replaying { return; }
    guard append_file(LOG, line) else { abort("cannot append to kv.log"); }
}

fn set(s: Store&, key: const u8[:], value: const u8[:]) -> bool {
    guard valid(key, 32) && (value.len == 0 || valid(value, 64)) else { return false; }
    var k: u8[..32] = [];
    k.append(key);
    let at = s.index.get(k);
    if at {
        let i = at;                                   // a copy: `at` points into the index
        s.pairs[i].value = [];
        s.pairs[i].value.append(value);
    } else {
        s.pairs.push(Pair { key: key, value: value });
        s.index.insert(k, s.pairs.len - 1);
    }
    log_change(s, str("set\t", key, "\t", value, "\n"));
    return true;
}

fn get(s: Store&, key: const u8[:]) -> const u8[:], bool {
    guard key.len <= 32 else { return "", false; }
    var k: u8[..32] = [];
    k.append(key);
    let at = s.index.get(k);
    guard at else { return "", false; }
    return s.pairs[at].value[..], true;
}

fn del(s: Store&, key: const u8[:]) -> bool {
    guard key.len <= 32 else { return false; }
    var k: u8[..32] = [];
    k.append(key);
    let at = s.index.get(k);
    guard at else { return false; }
    let i = at;
    // swap_remove moves the last record into slot i: fix its index entry.
    s.pairs.swap_remove(i);
    s.index.remove(k);
    if i < s.pairs.len { s.index.insert(s.pairs[i].key, i); }
    log_change(s, str("del\t", key, "\n"));
    return true;
}

// The snapshot: the records' image, then 16 hex digits of its checksum.
// from_bytes proves the image is a well-formed Pair array (safe to use);
// only the checksum says it is the one we wrote.
fn save_snapshot(s: Store&) {
    var plain: Pair[>..] = [];
    plain.append(s.pairs);
    var file = to_bytes(plain);
    format_uint(file, fnv1a(to_bytes(plain)), 16, 16, '0');
    guard write_file_atomic(SNAPSHOT, file) else { abort("cannot write kv.snapshot"); }
    write_file(LOG, "");
}

fn load_snapshot(s: Store&) -> bool {
    var file: u8[>..] = [];
    if !read_file(SNAPSHOT, file) { return true; }   // no snapshot yet: an empty store
    guard file.len >= 16 else { return false; }
    let image = file[..file.len - 16];
    let sum, ok = parse_uint(file[file.len - 16..], 16);
    guard ok && sum == fnv1a(image) else { return false; }
    let loaded, good = from_bytes<Pair[>..]>(image);
    guard good else { return false; }
    for p in loaded {
        s.pairs.push(p);
        s.index.insert(p.key, s.pairs.len - 1);
    }
    return true;
}

fn replay_log(s: Store&) {
    var text: u8[>..] = [];
    if !read_file(LOG, text) { return; }
    s.replaying = true;
    defer s.replaying = false;
    each_split(text, '\n') {
        let f = split(it, '\t');
        if f.len == 3 && f[0] == "set" { set(s, f[1], f[2]); }
        else if f.len == 2 && f[0] == "del" { del(s, f[1]); }
    };
}

// Opens the store from the files in the current directory.
fn open(s: Store&) {
    guard load_snapshot(s) else { abort("kv.snapshot is damaged"); }
    replay_log(s);
}

fn list(s: Store&) {
    var sorted: Pair[>..] = [];
    sorted.append(s.pairs);
    sort(sorted) { a, b => compare(a.key, b.key) < 0 };
    for p in sorted { print("  ", p.key, " = ", p.value); }
}

fn self_test() {
    {
        var s = Store { .. };
        open(s);
        set(s, "city", "Paris");
        set(s, "language", "Goose");
        set(s, "editor", "vim");
        set(s, "editor", "emacs");                    // an overwrite
        set(s, "temp", "to be deleted");
        del(s, "temp");
        print("refuses a 40-byte key: ", !set(s, "a key that is far too long for 32 bytes", "x"));
        print("first session, ", s.pairs.len, " keys:");
        list(s);
    }
    {
        var s = Store { .. };                         // a restart: everything from kv.log
        open(s);
        print("after a restart (log replayed):");
        list(s);
        let v, found = get(s, "editor");
        print("get editor -> ", v, " (", found, ")");
        save_snapshot(s);
        set(s, "year", "2026");                       // after the snapshot: in the log
        del(s, "city");
    }
    {
        var s = Store { .. };                         // snapshot plus the log since
        open(s);
        print("after compact, two more changes and a restart:");
        list(s);
        let v, found = get(s, "city");
        print("get city -> found ", found);
    }
    // Damage one byte of the snapshot: the checksum notices.
    var file: u8[>..] = [];
    read_file(SNAPSHOT, file);
    file[3] ^= 1;
    write_file(SNAPSHOT, file);
    var s = Store { .. };
    print("damaged snapshot accepted: ", load_snapshot(s));
}

fn usage() {
    write_stderr("usage: 05_kv_store set KEY VALUE | get KEY | del KEY | list | compact\n");
    exit(2);
}

fn main() {
    let a = args();
    if a.len == 1 { self_test(); return; }
    var s = Store { .. };
    open(s);
    let cmd = a[1];
    if cmd == "set" && a.len == 4 {
        guard set(s, a[2], a[3]) else { write_stderr("keys: 1-32 bytes, values: up to 64, no tabs or newlines\n"); exit(2); }
    } else if cmd == "get" && a.len == 3 {
        let v, found = get(s, a[2]);
        guard found else { exit(1); }
        print(v);
    } else if cmd == "del" && a.len == 3 {
        guard del(s, a[2]) else { exit(1); }
    } else if cmd == "list" && a.len == 2 {
        list(s);
    } else if cmd == "compact" && a.len == 2 {
        save_snapshot(s);
    } else {
        usage();
    }
}
