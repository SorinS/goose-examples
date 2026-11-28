// No implicit copies: copying anything bigger than a fixed-size value is visible.
//
// Teaches: fixed-size values (scalars, plain structs, fixed arrays,
// references, slices) copy silently, like in C. Strings, growable arrays
// and other non-fixed values never do: they bind by reference, and when
// you want an independent O(n) copy you write copy(x).
//
//   goose run 02-memory-model/02_no_implicit_copies.goose

struct P { x: i64, y: i64 }

// A slice parameter borrows the caller's array: no copy.
fn sum(xs: i64[:]) -> i64 {
    var t = 0;
    for x in xs { t += x; }
    return t;
}

// A by-value non-fixed parameter is owned by the callee, like a local.
// The caller must hand it a fresh value: a literal, a call result, or copy(x).
fn grow_and_count(xs: i64[>..]) -> i64 {
    xs.push(100);
    return xs.len;
}

fn main() {
    // Fixed-size: assignment copies.
    let p = P { 1, 2 };
    var q = p;
    q.x = 10;
    print("p ", p, ", q ", q);

    var a: i64[>..] = [1, 2, 3];

    // An un-annotated binding of a non-fixed value is a reference to it.
    let alias = a;
    alias.push(4); // pushes onto a
    print("a after alias.push(4): ", a);

    // An explicit, visible copy.
    var b = copy(a);
    b.push(5);
    print("a ", a, ", b ", b);

    // var c: i64[>..] = a;
    //   error: a is not fixed-size and is not copied implicitly (§4.1):
    //   pass copy(a) for a copy, or bind it by reference

    print("sum(a) = ", sum(a)); // borrowed, nothing copied
    print("grow_and_count(copy(a)) = ", grow_and_count(copy(a)), "; a still has ", a.len);
    // grow_and_count(a);
    //   error: a is not fixed-size and is not copied implicitly (§4.1): ...

    // A function's own local is moved out by `return`, not copied: the
    // callee builds its result directly in the caller's variable.
    var squares = make_squares(5);
    squares.push(25);
    print("squares ", squares);
}

fn make_squares(n: i64) -> i64[>..] {
    var out: i64[>..] = [];
    for i in n { out.push(i * i); }
    return out; // no copy: `out` was the caller's `squares` all along
}
