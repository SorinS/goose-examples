// Time: wall clock, monotonic clock, and sleeping.
//
// Teaches: os::time() is seconds since the Unix epoch (wall clock, for
// timestamps); os::clock() is a monotonic high-resolution clock (for
// measuring durations, never goes back); the _ns forms are integers.
// The output changes on every run, so the tests only run it.
//
//   goose run 06-stdlib-and-os/03_time.goose
//
// test: varies

import std;
import os;

fn fib(n: i64) -> i64 {
    var a = 0;
    var b = 1;
    for i in n {
        let t = a + b;
        a = b;
        b = t;
    }
    return a;
}

fn main() {
    let now = time();
    var line: u8[>..] = [];
    format_flt(line, now, 3);
    print("seconds since 1970: ", line, " (about ", (now / 86400.0 / 365.25) as! i64, " years)");

    let t0 = clock_ns();
    var x = 0;
    for i in 1000 { x += fib(90) % 7; }
    let t1 = clock_ns();
    print("1000 x fib(90) took ", (t1 - t0) / 1000, " us (checksum ", x, ")");

    let s0 = clock();
    sleep_ms(50);
    let slept = clock() - s0;
    print("asked for 50 ms, slept ", (slept * 1000.0) as! i64, " ms");
}
