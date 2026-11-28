// Generics: untyped parameters, <T>, and monomorphization.
//
// Teaches: a parameter with no type is generic; `<T>` says two parameters
// share a type, or names a type no parameter carries (then the call
// spells it: zero<f64>()). Every instantiation is compiled and checked
// separately with concrete types, so there are no trait bounds: a generic
// body may do whatever the concrete type allows, and an error names the
// instantiation and the call chain that produced it.
//
//   goose run 03-functions-and-generics/01_generics.goose

fn twice(x) { x + x }

fn span<T>(a: T, b: T) -> T { if a > b { a - b } else { b - a } }

fn zero<T>() -> T { default<T>() }

// Generic over an array's element type; takes any array kind as a slice.
fn largest<T>(xs: T[:]) -> T {
    var best = xs[0];
    for x in xs { if x > best { best = x; } }
    return best;
}

// A generic struct and a generic function over it.
struct Pair<T> { a: T, b: T }

fn swapped<T>(p: Pair<T>) -> Pair<T> { Pair<T> { p.b, p.a } }

// A generic `format` overload renders every Pair<T>.
fn format<T>(out: u8[>..]&, p: Pair<T>) { format(out, "<", p.a, " | ", p.b, ">"); }

struct Money { cents: i64 }

fn main() {
    print(twice(21), " ", twice(1.5), " ", span(3, 8), " ", span(2.5, 1.0));
    print(zero<f64>() + 0.5, " ", zero<i32>());

    let ints:  i64[4] = [4, 15, 8, 16];
    let small: u8[3]  = [7, 200, 3];
    print(largest(ints), " ", largest(small), " ", largest([1.5, -2.0]));

    let p = Pair { a: 1, b: 2 };
    print(p, " -> ", swapped(p), "; ", swapped(Pair { a: "x", b: "y" }));

    // twice(Money { 5 }) works too: + is memberwise on all-number structs.
    print(twice(Money { 5 }));
    // largest([Money { 1 }, Money { 2 }]) does not, since structs have no `>`:
    //   error: ordering comparison requires numeric operands, got Money and Money
    //       for x in xs { if x > best { best = x; } }
    //     in fn largest(Money[:]) instantiated from ...
    //     in fn main() instantiated from ...
}
