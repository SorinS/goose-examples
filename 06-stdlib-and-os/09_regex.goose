// Regular expressions with the `regex` module.
//
// Teaches: compile a pattern once (Rust regex-crate syntax, on bytes;
// no anchors or \b), then find, test, iterate captures, and replace.
// compile(pattern, err) reports a bad pattern instead of aborting.
// Captured groups are slices into the text: nothing is copied.
//
//   goose run 06-stdlib-and-os/09_regex.goose

import std;
import regex;

let LOG = """
    2026-11-15 12:00:01 GET /index.html 200 512
    2026-11-15 12:00:02 GET /missing 404 0
    2026-11-15 12:00:05 POST /api/login 200 87
    2026-11-15 12:00:09 GET /index.html 304 0
    """;

fn main() {
    let line_re = regex::compile("""(\d{4})-(\d\d)-(\d\d) [\d:]+ ([A-Z]+) (\S+) (\d{3}) (\d+)""");
    var bytes = 0;
    regex::each_captures(line_re, LOG) { c =>
        let size, _ = parse_int(regex::group(c, 7));
        bytes += size;
        print(regex::group(c, 4), " ", regex::group(c, 5), " -> ", regex::group(c, 6));
    };
    print(bytes, " bytes served");

    let errors = regex::compile(" [45]\\d\\d ");
    // The search functions take the Regex by reference, so it must live in
    // a variable: regex::matches(regex::compile("POST"), LOG) gives
    //   error: ... cannot pass regex::Regex as regex::Regex&
    // (a temporary has no root; see 02-memory-model/05_const_ref_params.goose).
    let post = regex::compile("POST");
    print(regex::count(errors, LOG), " error responses; any POST: ", regex::matches(post, LOG));

    let login = regex::compile("(?i)LOGIN");
    let start, end = regex::find(login, LOG);
    print("'login' at ", start, "..", end, ": ", LOG[start..end]);

    // Replace each {{name}} with a value, computed per match by the block.
    var out: u8[>..] = [];
    let field = regex::compile("""\{\{\s*(\w+)\s*\}\}""");
    regex::format_replaced(out, field, "Hello {{ who }}, you have {{n}} messages.") { caps =>
        let name = regex::group(caps, 1);
        if name == "who" { "goose" } else if name == "n" { "3" } else { "?" }
    };
    print(out);

    var err: u8[>..] = [];
    regex::compile("^anchored", err);
    print("bad pattern: ", err);
}
