// Stopping the program: assert, abort and exit.
//
// Teaches: `assert(c)` aborts unless c holds (and narrows an optional);
// `abort(msg)` stops with a message on stderr and exit status 1; `exit(code)`
// ends the program with that status. None of them is catchable, and none
// runs `defer` bodies. The checker knows abort and exit never return, so
// a branch ending in one needs no value, even through a wrapper function.
// Runtime checks (bounds, division by zero, --debug overflow) abort the
// same way, naming the source line.
//
// This program deliberately ends with exit status 3.
//
//   goose run 04-errors-and-testing/05_assert_abort_exit.goose; echo "status $?"
//
// test: exit=3

fn fail(what: const u8[:]) { abort(str("cannot ", what)); }

// Ends in a call to a function that never returns: no dummy value needed.
fn checked_div(a: i64, b: i64) -> i64 {
    if b != 0 { a / b } else { fail("divide by zero") }
}

fn lookup(xs: i64[:], i: i64) -> i64? {
    if i >= 0 && i < xs.len { return xs[i]; }
    return null;
}

fn main() {
    print("10 / 2 = ", checked_div(10, 2));

    let xs: i64[3] = [10, 20, 30];
    let r = lookup(xs, 1);
    assert(r); // narrows: r is an i64& from here on
    print("xs[1] = ", r);
    assert(xs.len == 3 && r == 20);

    // What a failure looks like on stderr (each ends the program, status 1):
    //   checked_div(1, 0)    goose runtime error: cannot divide by zero (05_assert_abort_exit.goose:LINE)
    //   assert(xs.len == 4)  goose runtime error: assert failed (05_assert_abort_exit.goose:LINE)
    //   xs[i] with i == 3    goose runtime error: index 3 out of bounds (length 3) (05_assert_abort_exit.goose:LINE)

    print("leaving with status 3");
    exit(3);
}
