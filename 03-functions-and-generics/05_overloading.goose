// Overloading: one name, several parameter types, chosen at compile time.
//
// Teaches: functions overload on parameter types (never on the result
// type). An exact match wins over a generic one, which wins over one that
// needs a conversion (array to slice, widening). The `format` overload is
// the hook print/str/format use to render a type, and it is looked up in
// the type's own namespace, so the type decides how it prints.
//
//   goose run 03-functions-and-generics/05_overloading.goose

fn describe(x: i64) -> u8[>..] { str("int ", x) }
fn describe(x: f64) -> u8[>..] { str("float ", x) }
fn describe(x: bool) -> u8[>..] { str("bool ", x) }
fn describe(xs: i64[:]) -> u8[>..] { str(xs.len, " ints, first ", xs[0]) }
fn describe(s: const u8[:]) -> u8[>..] { str("text '", s, "'") }

// A generic fallback: used only when nothing more specific matches.
fn describe<T>(x: T) -> u8[>..] { str("something: ", x) }

import std;

struct Celsius { deg: f64 }
struct Rgb { r: u8, g: u8, b: u8 }

// format overloads: how these types render inside print/str/format.
fn format(out: u8[>..]&, t: Celsius) { format(out, t.deg, "°C"); }

fn format(out: u8[>..]&, c: Rgb) {
    out.push('#');
    for v in [c.r, c.g, c.b] { format_uint(out, v, 16, 2, '0'); }
}

fn main() {
    let xs: i64[3] = [4, 8, 15];
    print(describe(7));
    print(2.5.describe());
    print(describe(true));
    // xs is an i64[3]. The slice overload would need a conversion (array
    // to slice), so the generic exact match wins. A real slice picks the
    // slice overload:
    print(xs.describe());
    print(describe(xs[1..]));
    print(describe("goose"));
    print(describe(Celsius { 21.5 })); // the generic one, which prints via format

    // The format hook applies everywhere a value is rendered, even nested.
    let palette: Rgb[2] = [Rgb { 255, 128, 0 }, Rgb { 0, 0, 16 }];
    print(palette, " ", str(Celsius { -3.0 }).len, " bytes");

    // Ties are errors, not guesses: given only f(x: i32) and f(x: i64),
    // f(some_u8) widens equally well to both:
    //   error: ambiguous call to f: multiple overloads match equally well
}
