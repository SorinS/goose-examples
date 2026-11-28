// Calling C: extern fn binds a Goose signature to a C symbol.
//
// Teaches: `extern fn name(...) -> T;` calls the C function `name`;
// `= "sym"` binds a different C name. Only types with a plain C shape
// may cross: scalars and bool, flat fixed-size structs and arrays (by
// value, or by reference as a pointer), slices of those (as a
// { data, len } struct) and a u8[>..]& builder. Anything else is
// rejected at the declaration. The C standard library and libm are
// always linked, so this runs under both `goose run` and `goose build`.
// 07_own_c.goose adds C of the program's own.
//
// The C side is outside Goose's guarantees: a wrong pointer or length
// there is a C bug, and nothing checks it.
//
//   goose run 06-stdlib-and-os/06_extern_c.goose

import std;

extern fn hypot(x: f64, y: f64) -> f64;
extern fn cube_root(x: f64) -> f64 = "cbrt";
// C's `int abs(int)`: int is 32 bits everywhere Goose runs, so i32.
// (`long` is not: 32 bits on Windows, 64 elsewhere, so avoid it.)
extern fn c_abs(x: i32) -> i32 = "abs";

// struct Msg { text: u8[] }
// extern fn takes_msg(m: Msg);
//   error: extern fn takes_msg: parameter m of type Msg cannot cross to C:
//   only fixed-size values cross by value

fn main() {
    print("hypot(3, 4) = ", hypot(3.0, 4.0));
    // libm may return a neighboring value for cbrt(27), so show 3 places.
    var line: u8[>..] = [];
    format_flt(line, cube_root(27.0), 3);
    print("cbrt(27) = ", line);
    print("abs(-42) = ", c_abs(-42));
}
