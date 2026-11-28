// Exceptions, as a library: exception::try and exception::throw.
//
// Teaches: the standard `exception` module packages `return ... from` as
// try/throw, so a throw site does not need to name the function that
// catches. The error type is given at the try: owned text (u8[]), an
// integer, or your own struct or enum. Every throw must have a handler on
// every compile-time call path; an uncaught throw is a compile error, not
// a crash. Runtime failures (bounds checks, abort) are not catchable.
//
//   goose run 04-errors-and-testing/04_exceptions.goose

import std;
import exception;

struct ParseError { line: i64, code: i64 }

fn parse_all(text: const u8[:]) -> i64 {
    var total = 0;
    var line = 0;
    each_split(text, '\n') {
        line++;
        total += parse_line(it, line);
    };
    return total;
}

fn parse_line(s: const u8[:], line: i64) -> i64 {
    let v, ok = parse_int(trim(s));
    if !ok { exception::throw(ParseError { line: line, code: 1 }); }
    if v < 0 { exception::throw(ParseError { line: line, code: 2 }); }
    return v;
}

fn main() {
    // Text errors: E = u8[]. The body is a named function or a block; the
    // catch gets the error. Only one trailing block per call, so name one.
    fn risky() { exception::throw(str("cannot load item ", 42)); }
    exception::try<u8[]>(risky) { error => print("caught: ", error); };

    // A struct error, thrown from two calls down; the body writes an
    // enclosing local to hand its result out.
    for input in ["1\n2\n3", "1\nx\n3", "5\n-4"] {
        var sum = 0;
        fn body() { sum = parse_all(input); }
        var failed = false;
        exception::try<ParseError>(body) { e =>
            failed = true;
            let why = if e.code == 1 { "not a number" } else { "negative" };
            print("line ", e.line, ": ", why);
        };
        if !failed { print("sum ", sum); }
    }

    // finally: a third function value, run on every way out.
    fn work() { exception::throw(7); }
    fn handler(code: i64) { print("error code ", code); }
    exception::try<i64>(work, handler) { print("finally runs"); };

    // Calling work() outside any try does not compile:
    //   error: return from handler: no enclosing call of handler on this
    //   compile-time call path
}
