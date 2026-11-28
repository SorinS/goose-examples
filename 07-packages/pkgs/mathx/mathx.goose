// mathx: a tiny local package, used by 07-packages/01_local_package.goose (from ./pkgs/mathx).
//
// A package is a directory holding an entry module named after it
// (mathx/mathx.goose), possibly more modules beside it, and possibly C
// (with a mathx.build sidecar). By convention every file of the package
// declares the package's name as its namespace, so its names never clash
// with the program's: callers write mathx::gcd, mathx::Fraction.

import std;

namespace mathx;

let VERSION: const u8[:] = "1.0";

struct Fraction { num: i64, den: i64 }

// Euclid's algorithm. (std has gcd too; this is the package's own.)
fn gcd(a: i64, b: i64) -> i64 {
    var x = abs(a);
    var y = abs(b);
    while y != 0 {
        let t = x % y;
        x = y;
        y = t;
    }
    return x;
}

fn reduced(f: Fraction) -> Fraction {
    let g = gcd(f.num, f.den);
    let sign = if f.den < 0 { -1 } else { 1 };
    return Fraction { sign * f.num / g, sign * f.den / g };
}

fn add(a: Fraction, b: Fraction) -> Fraction { reduced(Fraction { a.num * b.den + b.num * a.den, a.den * b.den }) }

fn mul(a: Fraction, b: Fraction) -> Fraction { reduced(Fraction { a.num * b.num, a.den * b.den }) }

// Found through the type's namespace, so print(f) works anywhere.
fn format(out: u8[>..]&, f: Fraction) { format(out, f.num, "/", f.den); }
