// Result: an error you cannot forget to look at.
//
// `fun::Result<T, E>` is `Ok { value }` or `Err { err }`, the error's type
// a parameter: here an error code. Steps that may fail chain with
// `flat_map`, which stops at the first error; `map` changes a success and
// `map_err` handles an error; `or_else` gives a default. `try` turns a function in
// Go's style, a value and an error code, into a Result; `do` runs a block
// and catches what it throws with std's `exception` module, however deep.
//
//   goose run 10-functional/02_result.goose
import std;
import exception;
import fun from "./pkgs/fun";
import fun.result;

let E_SYNTAX: i64 = 1;
let E_RANGE:  i64 = 2;

fn parse(text: const u8[:]) -> fun::Result<i64, i64>.. {
    let n, ok = parse_int(text);
    if !ok { return fun::err<i64>(E_SYNTAX); }
    return fun::ok<i64>(n);
}

fn percent(n: i64) -> fun::Result<i64, i64>.. {
    if n < 0 || n > 100 { return fun::err<i64>(E_RANGE); }
    return fun::ok<i64>(n);
}

// An error handled: map_err's function gives a new Result for the error
// (another error, or a recovery).
fn moved(e: i64) -> fun::Result<i64, i64>.. { fun::err<i64>(e * 100) }

// Go's style: a value and an error code, 0 for none.
fn answer() -> i64, i64 { return 42, 0; }

fn main() {
    let inputs: (const u8[:])[4] = ["75", "250", "abc", "0"];
    for text in inputs {
        let r: fun::Result<i64, i64> = parse(text).flat_map(percent);
        print(text, ": ", if r.is_ok() { "ok" } else { "error" },
              ", value or -1: ", r.or_else(-1),
              ", as a fraction: ", r.map() { it as f64 / 100.0 }.or_else(-1.0),
              ", error moved: ", r.map_err(moved).error());
    }
    let t: fun::Result<i64, i64> = fun::try(answer);
    print("try: ", t.must_get());
    // A throw from inside the block, caught as the Result's error.
    var depth = 3;
    fn dive(d: i64) -> i64 { if d > 2 { exception::throw(E_RANGE); } d }
    let d = fun::do<i64>() { dive(depth) * 10 };
    print("do with depth 3: error ", d.error());
    depth = 1;
    let d2 = fun::do<i64>() { dive(depth) * 10 };
    print("do with depth 1: ", d2.must_get());
}
