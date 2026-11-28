// Expected-output testing: a program whose whole output is the test.
//
// Teaches: for programs with a lot of deterministic output (a report, a
// parser's dump), the simplest test is to save the output once, review
// it, and compare every later run against it. This repository does that
// for every example: scripts/run_all.py runs each one at -O0, -O2,
// --debug and as a native binary, and compares stdout with
// <chapter>/expected/<name>.txt. `--update` rewrites those files after a
// change you have checked by eye.
//
// Keep such output deterministic: no times, no addresses, no entropy,
// no dictionary iteration order you did not choose. Sort before printing.
//
//   goose run 04-errors-and-testing/07_expected_output.goose
//   python3 scripts/run_all.py --only 04-errors-and-testing/07

import std;
import dictionary;

let TEXT = """
    the quick brown fox jumps over the lazy dog
    the dog barks and the fox runs
    """;

fn main() {
    var counts = dictionary<const u8[:], i64> {};
    var order: (const u8[:])[>..] = []; // first-seen order, our own choice
    each_word(TEXT) {
        if !counts.contains(it) { order.push(it); }
        counts.update(it, 0) { it += 1; };
    };
    // Sort by count, then alphabetically, so the order never depends on hashing.
    sort(order) { a, b =>
        let ca = counts.get(a);
        let cb = counts.get(b);
        assert(ca && cb);
        if ca != cb { ca > cb } else { compare(a, b) < 0 }
    };
    for w in order[..5] {
        let n = counts.get(w);
        assert(n);
        var bar: u8[>..] = [];
        for i in n { bar.push('#'); }
        var padded: u8[>..] = [];
        padded.append(w);
        while padded.len < 6 { padded.push(' '); }
        print(padded, " ", n, " ", bar);
    }
    print(counts.count, " distinct words");
}
