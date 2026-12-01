// Higher-order functions and trailing blocks.
//
// Teaches: a function can take another function as a compile-time
// parameter (`F`), passed by name or as a trailing block `{ ... }` with
// `it` or named parameters `a, b =>`. Every call is direct and inlinable,
// so map/filter/fold compile to plain loops. A block may read and write
// the caller's locals, and a `return` inside a block returns from the
// enclosing *named* function, so a hand-written iterator works like `for`.
//
//   goose run 03-functions-and-generics/02_blocks_and_hofs.goose

import std;

// `F` is a function parameter; `: fn(...)` on it would only be documentation.
fn each_pair<T, F>(xs: T[:]) {
    for i in 0..xs.len - 1 { F(xs[i], xs[i + 1]); }
}

fn each_step<F>(lo: i64, hi: i64, step: i64 = 1) {
    var i = lo;
    while i < hi {
        F(i);
        i += step;
    }
}

// The `return` in the block leaves first_multiple_of_7, not each_step.
fn first_multiple_of_7(lo: i64, hi: i64, step: i64) -> i64 {
    each_step(lo, hi, step) { if it % 7 == 0 { return it; } };
    return -1;
}

fn apply_twice<F>(x: i64) -> i64 { F(F(x)) }

fn inc(x: i64) -> i64 { x + 1 }

fn main() {
    let xs: i64[6] = [4, 8, 15, 16, 23, 42];

    // A block that writes an enclosing local.
    var gaps: i64[>..] = [];
    each_pair(xs) { a, b => gaps.push(b - a); };
    print("gaps ", gaps);

    // The standard library is written this way.
    let evens = xs.filter() { it % 2 == 0 };
    let doubled = xs.map() { it * 2 };
    let total = fold(xs, 0) { acc, x => acc + x };
    let big = xs.find() { it > 10 }; // an optional reference
    print("evens ", evens, ", doubled ", doubled, ", total ", total);
    if big { print("first > 10: ", big); }
    print("any > 40: ", xs.any() { it > 40 }, ", count odd: ", xs.count() { it % 2 == 1 });
    sort(gaps) { a, b => a > b };
    print("gaps descending ", gaps);
    print("first multiple of 7 in 10..40 stepping 3: ", first_multiple_of_7(10, 40, 3));
    // A named function passes the same way as a block.
    print(apply_twice(5, inc), " ", apply_twice(5) { it * 3 });

    each_split("a=1;b=2;c=3", ';') {
        let k, v, _ = split_once(it, '=');
        print("  ", k, " is ", v);
    };
}
