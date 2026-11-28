// const& parameters, and why a temporary cannot bind to one.
//
// Teaches: a `T&` parameter (const or not) refers to a place the caller
// owns: a variable, a field, an element. A temporary (a literal, a call
// result) is not such a place, so it cannot be passed to a reference
// parameter. In C++ `const T&` quietly extends a temporary's life; in
// Goose every reference has a *root* variable that bounds its lifetime,
// and a temporary has none that outlives the statement.
//
// What to do instead:
//   * small fixed-size types: take them by value (`p: P`). It is a copy
//     of a few bytes, and both variables and temporaries pass.
//   * arrays: take a slice (`xs: const i64[:]`). A slice of a temporary
//     is fine for the duration of the call.
//   * otherwise bind the temporary to a variable first, then pass it.
//
//   goose run 02-memory-model/05_const_ref_params.goose

struct P { x: i64, y: i64 }

// Reads through a reference; const promises not to write.
fn show_ref(p: const P&) { print("ref   ", p.x, ",", p.y); }

// The same by value: the usual choice for a small struct.
fn show_val(p: P) { print("value ", p.x, ",", p.y); }

// A writable reference parameter: the caller's variable changes.
fn move_right(p: P&, by: i64) { p.x += by; }

fn total(xs: const i64[:]) -> i64 {
    var t = 0;
    for x in xs { t += x; }
    return t;
}

fn make_list() -> i64[>..] {
    var r: i64[>..] = [];
    for i in 1..5 { r.push(i); }
    return r;
}

fn main() {
    var q = P { 3, 4 };
    show_ref(q); // a variable: fine
    show_val(q); // fine
    show_val(P { 1, 2 }); // a temporary by value: fine
    // show_ref(P { 1, 2 });
    //   error: no matching overload for call to show_ref
    //     candidate show_ref ...: argument 1: cannot pass P as const P&
    let tmp = P { 1, 2 }; // bind it first, then it has a root
    show_ref(tmp);

    move_right(q, 10);
    print("q after move_right: ", q);
    // move_right(P { 0, 0 }, 1);    the same error: cannot pass P as P&

    // A slice parameter accepts a temporary array: it lives until the
    // end of the statement, which covers the call.
    print("total(make_list()) = ", total(make_list()));
    print("total([5, 6, 7])  = ", total([5, 6, 7]));

    // But a slice of a temporary cannot be kept beyond its statement:
    // let view = make_list()[..];
    //   error: binding view to a slice rooted at a temporary, which does not
    //   outlive it (§9.2): a temporary lasts until the end of its statement,
    //   so bind it to a variable of its own first
    let list = make_list();
    let view = list[1..];
    print("view ", view);
}
