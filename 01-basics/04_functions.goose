// Functions: multiple results, default parameters, method-call syntax.
//
// Teaches: free functions (there are no methods), several return values
// as a calling convention (not a tuple), the trailing-bool "did it work"
// idiom, parameter defaults, `x.f(a)` meaning `f(x, a)`, reference
// parameters, and nested functions that use their parent's locals.
//
//   goose run 01-basics/04_functions.goose

// Several results. By custom a trailing bool says whether the rest mean anything.
fn divide(a: i64, b: i64) -> i64, bool {
    if b == 0 { return 0, false; }
    return a / b, true;
}

// Several results of different types.
fn min_max(xs: i64[:]) -> i64, i64 {
    var lo = xs[0];
    var hi = xs[0];
    for x in xs {
        if x < lo { lo = x; }
        if x > hi { hi = x; }
    }
    return lo, hi;
}

// Trailing parameters may have defaults; a call may leave them out.
fn clamp_to(x: i64, lo: i64 = 0, hi: i64 = 100) -> i64 {
    if x < lo { lo } else if x > hi { hi } else { x }
}

// The result type can be inferred from the body's final expression.
fn square(x: i64) { x * x }

// A reference parameter writes the caller's variable. The caller passes
// the variable itself; no `&` at the call.
fn bump(n: i64&, by: i64 = 1) { n += by; }

fn main() {
    let q, ok = divide(7, 2);
    print("7 / 2 = ", q, " ok=", ok);
    let _, ok2 = divide(1, 0);
    print("1 / 0 ok=", ok2);
    // In a value context a call gives its first result.
    print("divide(9, 3) = ", divide(9, 3));

    // Assigning results to variables that already exist uses plain `=`.
    var r = 0;
    var good = false;
    r, good = divide(10, 5);
    print("r=", r, " good=", good);

    let xs: i64[5] = [4, -2, 15, 8, 0];
    let lo, hi = min_max(xs);
    print("min ", lo, " max ", hi);

    print(clamp_to(250), " ", clamp_to(-5, -10), " ", clamp_to(50, 0, 20));

    // UFCS: x.f(a) is f(x, a), for any function.
    print(square(7), " ", 7.square(), " ", 250.clamp_to(0, 99));

    var counter = 10;
    bump(counter);
    counter.bump(5);
    print("counter ", counter);

    // A nested function reads and writes the enclosing function's locals.
    var total = 0;
    fn add(v: i64) { total += v; }
    for x in xs { add(x); }
    print("total ", total);
}
