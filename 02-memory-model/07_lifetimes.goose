// Lifetimes without annotations: a reference never outlives what it points into.
//
// Teaches: the whole "borrow checker" is one rule: a reference or slice
// must not outlive the variable that owns its target. That variable is
// the reference's *root*; roots are inferred, never written (there is no
// 'a syntax). A function returning a slice of one of its arguments is
// rooted at that argument; one that may return either of two arguments
// is rooted at both. There are no aliasing rules: two references to the
// same thing are fine.
//
//   goose run 02-memory-model/07_lifetimes.goose

import std;

// The result points into a or b, so it is rooted at both arguments.
fn longest(a: const u8[:], b: const u8[:]) -> const u8[:] { if a.len >= b.len { a } else { b } }

// Returning a slice of the argument: fine, the caller owns it.
fn first_word(s: const u8[:]) -> const u8[:] {
    let sp = find(s, " ");
    if sp < 0 { s } else { s[..sp] }
}

// fn dangling() -> const u8[:] {
//     var local: u8[>..] = [];
//     local.append("gone");
//     return local[..];
// }
//   error: returning a reference rooted in local, which dies with this
//   function (§9.2)
// Return the owned value instead (-> u8[>..], `return local;`): it is
// built directly in the caller's variable, so that costs no copy.

fn main() {
    var outer: u8[>..] = [];
    outer.append("outer text");
    print(first_word(outer));

    var w: const u8[:] = outer[..];
    {
        var inner: u8[>..] = [];
        inner.append("inner, longer text");
        let best = longest(outer, inner); // fine: best dies with inner
        print("longest: ", best);
        // w = longest(outer, inner);
        //   error: storing a reference rooted at inner, which does not
        //   outlive the destination (§9.2)
    }
    print("w: ", w);

    // Two references to one element, both writable: allowed. Without
    // shared-memory threads, aliasing alone cannot break type safety.
    var xs: i64[>..] = [1, 2, 3];
    let r1 .= xs[0];
    let r2 .= xs[0];
    r1 += 10;
    r2 += 100;
    print("xs[0] = ", xs[0], ", r1 .== r2: ", r1 .== r2);
}
