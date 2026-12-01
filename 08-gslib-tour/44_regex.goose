// Regular expressions with anchors: std's regex plus ^ $ \A \z \b \B and
// the m flag, from gslib.
//
// Goose's std `regex` follows Rust's regex crate: leftmost-first matching
// on bytes, compiled up front into DFAs so a search is one table lookup per
// byte, with no backtracking blow-ups. It leaves out the assertions, and
// gslib's `regex` is the same module with them added, under the same name
// and API: a program swaps `import regex;` for `import gslib.regex;`
// (never both). `\A` and `\z` tie a pattern to the text's ends, `^` and
// `$` too, or to each line's under `(?m)`; `\b` holds between a word byte
// and a non-word one, `\B` where it does not.
//
//   goose run 08-gslib-tour/44_regex.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.regex;

fn main() {
    // A search finds a match anywhere; find gives its start and end.
    let date = regex::compile("""(\d{4})-(\d{2})-(\d{2})""");
    let s, e = regex::find(date, "released on 2026-11-29, patched later");
    print("date at ", s, "..", e);
    regex::each_captures(date, "from 2026-01-05 to 2026-02-14") { c =>
        print("  year ", regex::group(c, 1), " month ", regex::group(c, 2), " day ", regex::group(c, 3));
    };

    // Validation needs both ends tied: without \A...\z, "user-1" would
    // match at "user".
    let name = regex::compile("""\A[a-z_][a-z0-9_]*\z""");
    let loose = regex::compile("""[a-z_][a-z0-9_]*""");
    for t in ["user_1", "1user", "user-1"] {
        print("name ", t, ": anchored ", regex::matches(name, t), ", unanchored ", regex::matches(loose, t));
    }
    // $ (without m) and \z both refuse a final newline, unlike Perl's $.
    let ok_line = regex::compile("^ok$");
    print("\"ok\\n\" matches ^ok$: ", regex::matches(ok_line, "ok\n"));

    // Word boundaries: \bcat\b is the word cat, not the cat in "concatenate".
    let cat = regex::compile("""\bcat\b""");
    let text = "cat, cats and concatenate; the cat.";
    let any_cat = regex::compile("cat");
    print("\\bcat\\b: ", regex::count(cat, text), " of ", regex::count(any_cat, text), " cats");
    var out: u8[>..] = [];
    regex::format_replaced(out, cat, text) { c => "dog" };
    print(out);
    var inner: u8[>..] = [];
    let in_word = regex::compile("""\B\w+""");
    regex::each_match(in_word, "go fast") { a, b => format(inner, a, "..", b, " "); };
    print("\\B\\w+ in \"go fast\": ", inner[..inner.len - 1]);

    // Multi-line: under (?m), ^ and $ hold at every line, so settings are
    // read without splitting the text first.
    let config = "# a comment\nhost: example.com\nport: 8080\n  indented: no\nmode:\n";
    let setting = regex::compile("""(?m)^(\w+):[ \t]*(.*)$""");
    regex::each_captures(setting, config) { c =>
        print("setting ", regex::group(c, 1), " = [", regex::group(c, 2), "]");
    };
    let whole = regex::compile("""^(\w+):[ \t]*(.*)$""");
    print("without m: ", regex::count(whole, config), " settings");

    // A pattern from a user: compile with an error buffer instead of
    // letting it abort.
    var err: u8[>..] = [];
    let bad = regex::compile("""(\d+""", err);
    print(err);
}
