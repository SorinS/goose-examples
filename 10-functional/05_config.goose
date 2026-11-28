// Reading a port from config lines with Option, Result and Either:
// whether there is a port, whether it is a good one, and what to report.
//
//   goose run 10-functional/05_config.goose

import std;
import fun from "./pkgs/fun";
import fun.option;
import fun.result;
import fun.either;

let E_MISSING: i64 = 1;
let E_SYNTAX:  i64 = 2;
let E_RANGE:   i64 = 3;

// The value after "port=", if the line has one.
fn port_field(line: const u8[:]) -> fun::Option<const u8[:]> {
    let key = "port=";
    if line.len > key.len && line[..key.len] == key { return fun::some(line[key.len..]); }
    return fun::none<const u8[:]>();
}

fn parse_port(text: const u8[:]) -> fun::Result<i64, i64>.. {
    let n, ok = parse_int(text);
    if !ok { return fun::err<i64>(E_SYNTAX); }
    return fun::ok<i64>(n);
}

fn in_range(n: i64) -> fun::Result<i64, i64>.. {
    if n < 1 || n > 65535 { return fun::err<i64>(E_RANGE); }
    return fun::ok<i64>(n);
}

fn checked(text: const u8[:]) -> fun::Result<i64, i64>.. { parse_port(text).flat_map(in_range) }

fn describe(e: i64) -> const u8[:] {
    if e == E_MISSING { return "no port"; }
    if e == E_SYNTAX { return "not a number"; }
    return "out of range";
}

fn main() {
    let lines: (const u8[:])[4] = ["port=8080", "port=99999", "port=http", "host=example.com"];
    for line in lines {
        // Option -> Result: a missing field is an error too
        let port = port_field(line).match_with(checked) { fun::err<i64>(E_MISSING) };
        // Result -> Either: the port, or a message
        let shown: fun::Either<const u8[:], i64> = port.to_either().map_left(describe);
        fn report(msg: const u8[:]) { print(line, ": ", msg, ", using 80"); }
        fun::for_each(shown, report) { print(line, ": port ", it); };
        print("  listening on ", port.or_else(80));
    }
}
