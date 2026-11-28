// tv: what the tests share, counting checks.

namespace tv;

var checks = 0;
var failures = 0;

fn check(what: const u8[:], ok: bool) {
    checks++;
    if !ok {
        failures++;
        print("FAIL ", what);
    }
}

fn check_int(what: const u8[:], got: i64, want: i64) {
    check(what, got == want);
    if got != want { print("      got ", got, ", want ", want); }
}

fn check_str(what: const u8[:], got: const u8[:], want: const u8[:]) {
    check(what, got == want);
    if got != want { print("      got ", got, ", want ", want); }
}

// Prints the totals; exits 1 if anything failed.
fn done(name: const u8[:]) {
    print(name, ": ", checks, " checks, ", failures, " failures");
    if failures > 0 { exit(1); }
}
