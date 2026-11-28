// Strings and formatting: there is no string type, only arrays of bytes.
//
// Teaches: which u8 array to use for what (builder, finished string,
// small inline string, view), `print`/`format`/`str`, the std text
// functions (trim, find, split, words, parse_int, format_int, ...), and
// raw multi-line `"""` strings.
//
//   goose run 01-basics/05_strings.goose

import std;

struct Person { name: u8[..16], age: i32 }

fn main() {
    // u8[>..] is a builder: appending is a pointer bump.
    var s: u8[>..] = [];
    s.append("hello");
    s.push(','); // one byte: a char literal is a u8-sized integer
    format(s, " world! ", 6 * 7); // format appends the text of anything
    print(s, " [", s.len, " bytes]");

    // str(...) builds a fresh string, directly where it is going.
    let greeting = str("goose #", 1, " of ", 3);
    print(greeting);

    // A string literal is a `const u8[:]`: a read-only view of static data.
    // Copying it into a u8 array gives a writable value of its own.
    let frozen: u8[] = "fixed"; // sized once: a length and 5 bytes
    var small: u8[..8] = "hi"; // capacity 8, stored inline
    small.push('!');
    print(frozen, " ", small, " ", small.len, "/", small.cap);

    // Slicing copies nothing: a slice is a pointer and a count.
    let line = "  key = some value  ";
    let body = trim(line);
    let eq = find(body, "=");
    print("'", trim(body[..eq]), "' -> '", trim(body[eq + 1..]), "'");
    print("last 5 bytes: '", body[^5..], "'");

    // split returns slices into its input; words splits at whitespace runs.
    let parts = split("alice,30,paris", ',');
    print(parts.len, " parts: ", parts);
    print(words("  go   north "));
    let key, value, has = split_once("port=8080", '=');
    print(key, " / ", value, " / ", has);

    // Parsing: a value plus a trailing bool.
    let n, ok = parse_int("1234");
    let bad, ok2 = parse_int("12x4");
    print(n + 1, " ", ok, " ", bad, " ", ok2);
    let hex, ok3 = parse_int("ff", 16);
    print("0xff = ", hex, " ", ok3);

    // Number formatting with base, width and padding.
    var out: u8[>..] = [];
    format_int(out, 255, 16, 4, '0');
    out.append(" ");
    format_int(out, 42, 2, 8, '0');
    out.append(" ");
    format_flt(out, 3.14159, 2);
    print(out);

    // A char literal is an integer, so str('x') is "120". Index a string
    // and you get a byte.
    print(str('x'), " ", "text"[0], " ", ['a', 'b']);

    // Comparison is structural, across array kinds.
    print(s[..5] == "hello", " ", compare("apple", "banana"));

    // to_upper works in place on a writable slice.
    var shout: u8[>..] = [];
    shout.append("quiet");
    to_upper(shout);
    print(shout);

    // join, and UTF-8 helpers (no encoding is enforced; UTF-8 is a convention).
    var joined: u8[>..] = [];
    join(joined, parts, " | ");
    print(joined);
    var cps = 0;
    each_utf8("naïve") { cps++; };
    print("naïve: ", "naïve".len, " bytes, ", cps, " code points");

    // A struct with an inline string; a `format` overload decides how it prints.
    let p = Person { name: "ada", age: 36 };
    print(p);

    // Raw multi-line strings: no escapes; the closing """'s indentation
    // is removed from every line.
    print("""
        usage: wc [-l] file
          -l   count lines only
        """);
}

fn format(out: u8[>..]&, p: Person) { format(out, p.name, " (", p.age, ")"); }
