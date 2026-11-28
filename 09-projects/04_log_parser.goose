// A log parser: a web server's access log (the "combined" format) turned
// into a report. It combines embed_file, slices that point into the text
// instead of copying it, results with a trailing bool, a dictionary keyed by
// those slices, sorting with a block, and right-aligned columns.
//
//   goose run 09-projects/04_log_parser.goose              the bundled log
//   goose run 09-projects/04_log_parser.goose my.log       any log of yours
//
// Every Entry below holds slices into the log text: the whole file is
// read once into one buffer and nothing is copied out of it afterwards.

import std;
import os;
import dictionary;

// One request. The u8[:] fields are views of the log text.
struct Entry {
    ip:     const u8[:],
    method: const u8[:],
    path:   const u8[:],
    status: i64,
    bytes:  i64,
}

// 192.0.2.10 - - [15/Nov/2026:10:00:00 +0000] "GET / HTTP/1.1" 200 5120 "-" "agent"
// Returns the entry, or false for a line that is not one.
fn parse_line(line: const u8[:]) -> Entry, bool {
    var e = Entry { ip: "", method: "", path: "", status: 0, bytes: 0 };
    let ip, rest, has_ip = split_once(line, ' ');
    // The request is between the first two double quotes.
    let before, after, has_quote = split_once(rest, '"');
    let request, tail, has_end = split_once(after, '"');
    guard has_ip && has_quote && has_end else { return e, false; }
    let parts = words(request);                     // GET /path HTTP/1.1
    let fields = words(tail);                       // 200 5120 "-" "agent"
    guard parts.len == 3 && fields.len >= 2 else { return e, false; }
    let status, ok_status = parse_int(fields[0]);
    let bytes, ok_bytes = parse_int(fields[1]);
    guard ok_status && ok_bytes && status >= 100 && status <= 599 else { return e, false; }
    e.ip = ip;
    e.method = parts[0];
    e.path = parts[1];
    e.status = status;
    e.bytes = bytes;
    return e, true;
}

// A row of a "top N" table.
struct Count { key: const u8[:], n: i64 }

// The dictionary's entries as an array, most frequent first (ties by key,
// so the report is the same on every run).
fn ranked(d: dictionary<const u8[:], i64>&) -> Count[>..] {
    var rows: Count[>..] = [];
    d.each() { k, n => rows.push(Count { key: k, n: n }); };
    sort(rows) { a, b => a.n > b.n || (a.n == b.n && compare(a.key, b.key) < 0) };
    return rows;
}

// `text` padded on the left to `width` characters.
fn right(out: u8[>..]&, text: const u8[:], width: i64) {
    for i in max(0, width - text.len) { out.push(' '); }
    out.append(text);
}

fn report(log: const u8[:]) {
    var entries:   Entry[>..] = [];
    var bad_lines: i64[>..]   = [];
    var lineno = 0;
    each_split(log, '\n') {
        lineno++;
        guard it.len > 0;                           // the empty piece after the last newline
        let e, ok = parse_line(it);
        if ok { entries.push(e); } else { bad_lines.push(lineno); }
    };
    print(entries.len, " requests, ", bad_lines.len, " lines skipped (lines ", bad_lines, ")");

    var by_class: i64[6] = [0; 6];                  // 1xx .. 5xx, by status / 100
    var total_bytes = 0;
    var paths = dictionary<const u8[:], i64> {};
    var clients = dictionary<const u8[:], i64> {};
    var failing = dictionary<const u8[:], i64> {};
    for e in entries {
        by_class[e.status / 100] += 1;
        total_bytes += e.bytes;
        paths.update(e.path, 0) { it += 1; };
        clients.update(e.ip, 0) { it += 1; };
        if e.status >= 400 { failing.update(e.path, 0) { it += 1; }; }
    }

    print("\nstatus classes:");
    for c in 2..6 { print("  ", c, "xx  ", by_class[c]); }
    print("bytes sent: ", total_bytes, " (", total_bytes / max(1, entries.len), " per request)");
    print(clients.count, " distinct clients");

    print("\ntop paths:");
    let top = ranked(paths);
    for row, i in top {
        guard i < 5 else { break; }
        var line: u8[>..] = [];
        right(line, str(row.n), 4);
        format(line, "  ", row.key);
        print(line);
    }

    print("\npaths that failed (4xx and 5xx):");
    for row in ranked(failing) { print("  ", row.key, " x", row.n); }
}

fn main() {
    let a = args();
    if a.len >= 2 {
        var text: u8[>..] = [];
        guard read_file(a[1], text) else { abort(str("cannot read ", a[1])); }
        report(text);
        return;
    }
    // Read at compile time and stored in the program: no file to find at
    // run time, whatever the working directory.
    report(embed_file("data/access.log"));
}
