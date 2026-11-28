// A self-checking test, the way gslib's tests are written.
//
// Teaches: a test is just a program. It counts failures instead of
// stopping at the first one, prints a FAIL line naming each, prints a
// summary, and ends with exit status 1 if anything failed, so a script or
// CI can run it. Known-answer vectors go in a table of structs; generic
// `expect` helpers compare any printable type.
//
//   goose run 04-errors-and-testing/06_self_checking_test.goose

import std;

// --- The code under test ----------------------------------------------------

fn roman(n: i64) -> u8[>..] {
    let values: i64[13]     = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1];
    let digits: u8[..2][13] = ["M", "CM", "D", "CD", "C", "XC", "L", "XL", "X", "IX", "V", "IV", "I"];
    var out: u8[>..] = [];
    var left = n;
    for v, i in values {
        while left >= v {
            out.append(digits[i]);
            left -= v;
        }
    }
    return out;
}

fn is_leap(year: i64) -> bool { (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 }

// --- A tiny test harness ----------------------------------------------------

var passed = 0;
var failures = 0;

fn fail(what: const u8[:]) {
    print("FAIL ", what);
    failures++;
}

// Works for any pair of types that == and print understand.
fn expect<T>(name: const u8[:], got: T, want: T) {
    if got == want { passed++; } else { fail(str(name, ": got ", got, ", want ", want)); }
}

fn expect_text(name: const u8[:], got: const u8[:], want: const u8[:]) {
    if got == want { passed++; } else { fail(str(name, ": got '", got, "', want '", want, "'")); }
}

struct RomanCase { n: i64, want: u8[..16] }

// --- The tests ---------------------------------------------------------------

fn test_roman() {
    let cases: RomanCase[6] = [
        RomanCase { 1, "I" },
        RomanCase { 4, "IV" },
        RomanCase { 9, "IX" },
        RomanCase { 14, "XIV" },
        RomanCase { 1994, "MCMXCIV" },
        RomanCase { 2026, "MMXXVI" },
    ];
    for c in cases {
        let got = roman(c.n);
        expect_text(str("roman(", c.n, ")"), got, c.want);
    }
}

fn test_leap() {
    expect("is_leap(2024)", is_leap(2024), true);
    expect("is_leap(1900)", is_leap(1900), false);
    expect("is_leap(2000)", is_leap(2000), true);
    expect("is_leap(2026)", is_leap(2026), false);
}

fn main() {
    test_roman();
    test_leap();
    print(passed, " passed, ", failures, " failed");
    if failures > 0 { exit(1); }
}
