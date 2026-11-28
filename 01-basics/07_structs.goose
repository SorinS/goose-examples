// Structs: plain data, packed, with defaults and a text form of their own.
//
// Teaches: named and positional literals, field defaults and `..`,
// `let`/`const` fields, a `format` overload (how print renders your
// type), memberwise arithmetic, structural ==, and generic structs.
//
//   goose run 01-basics/07_structs.goose

struct Unit {
    kind: i32,
    hp:   i32 = 100, // a default, used when a literal leaves the field out
    x:    f32,
    y:    f32,
    name: u8[..12], // a small string stored inline: Unit stays fixed-size
}

struct V2 { x: f64, y: f64 }

// A field marked `let` is not assigned after construction.
struct Account { let id: i64, balance: i64 }

struct Pair<T> { a: T, b: T }

// A `format` overload: print, str and format all render a V2 this way.
fn format(out: u8[>..]&, v: V2) { format(out, "(", v.x, ", ", v.y, ")"); }

fn length2(v: V2) -> f64 { v.x * v.x + v.y * v.y }

// A global var given only a type starts with every field at its default.
var selected: Unit;

fn main() {
    let a = Unit { kind: 1, x: 1.5, y: 2.5, name: "scout" }; // named: hp is 100
    let b = Unit { 2, 50, 0, 0, "tank" }; // positional: all fields, in order
    let c = Unit { kind: 3, .. }; // `..`: everything else gets its default
    print(a);
    print(b.name, " has ", b.hp, " hp");
    print(c, " / selected.hp = ", selected.hp);

    // Fixed-size structs copy on assignment, like C.
    var d = a;
    d.hp -= 30;
    print("a.hp ", a.hp, ", d.hp ", d.hp);

    // Arithmetic applies memberwise when every leaf is a number;
    // there is no operator overloading beyond this.
    let p = V2 { 1.0, 2.0 };
    let q = V2 { 0.5, 0.5 };
    var r = p + q;
    r *= 2;
    print(p, " + ", q, " = ", p + q, "; doubled ", r, "; |r|^2 = ", r.length2());

    // == compares memberwise.
    print("p == V2 { 1.0, 2.0 }: ", p == V2 { 1.0, 2.0 });

    var acct = Account { id: 7, balance: 100 };
    acct.balance += 50;
    // acct.id = 8;
    //   error: cannot assign to let id (§4.4)
    print("account ", acct.id, " balance ", acct.balance);

    // Generic structs are monomorphized; T is inferred from the fields.
    let ints = Pair<i64> { 1, 2 };
    let floats = Pair { a: 0.5, b: 1.5 };
    print(ints, " ", floats);
}
