// References and optionals: no pointers, no null references, no `*` or `->`.
//
// Teaches: `T&` references are transparent (they act as their target),
// `.=` binds or rebinds the reference itself, `.==` compares identity,
// `T?` is a nullable reference that must be narrowed (by if, while,
// guard or assert) before use.
//
//   goose run 01-basics/09_references.goose

struct Node { v: i64, next: Node? }

// "Found or not" is an optional: a reference into the input, or null.
fn first_at_least(xs: i64[:], min: i64) -> i64? {
    for &x in xs { if x >= min { return x; } }
    return null;
}

fn tenfold(p: i64?) -> i64 {
    guard p else { return 0; } // after the guard, p is an i64&
    p * 10
}

fn main() {
    var xs: i64[>..] = [10, 20, 30];
    var r .= xs[0]; // r refers to element 0
    var c = xs[0]; // c is a copy of element 0
    r = 11; // writes through: xs[0] is now 11
    c = 99; // writes only the copy
    r .= xs[2]; // rebinding: r now refers to element 2
    r += 1;
    print(xs, " c=", c, " r=", r);
    print("same element: ", r .== xs[2], ", equal value: ", r == xs[2]);

    // push returns a reference to the new element, and elements of a
    // grow-only array never move, so it stays valid.
    let first .= xs.push(40);
    for i in 1000 { xs.push(i); }
    first += 1;
    print("xs[3] = ", xs[3], " after 1000 more pushes");

    let ys: i64[4] = [1, 5, 8, 2];
    let big = first_at_least(ys, 5);
    if big { print("first >= 5 is ", big); } else { print("none"); }
    print("none >= 100: ", first_at_least(ys, 100) == null);
    let v = 4;
    print(tenfold(v), " ", tenfold(null));

    // A linked list through optionals; `while cur` re-narrows each time.
    var n3 = Node { v: 3, next: null };
    var n2 = Node { v: 2, next: n3 };
    var n1 = Node { v: 1, next: n2 };
    var cur: Node? = n1;
    var sum = 0;
    while cur {
        sum += cur.v;
        cur .= cur.next;
    }
    print("list sum ", sum);
    // print(n1.next.v);
    //   error: optional value must be narrowed (if/guard/assert) before use
}
