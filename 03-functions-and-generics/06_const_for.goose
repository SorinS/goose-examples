// Compile-time reflection: const for and const if.
//
// Teaches: `const for` repeats a piece of code once per field of a struct,
// per variant of an enum, per type in a list, or per constant. Each copy
// is ordinary code, specialized at compile time: no runtime metadata, no
// reflection API. `const if` picks code by a compile-time condition. This
// is how you write "for every field" functions once (printers, encoders,
// validators) without macros.
//
//   goose run 03-functions-and-generics/06_const_for.goose

struct Point { x: i64, y: i64, label: u8[..8] }

struct Config { name: u8[..16], port: i64 = 8080, debug: bool = false }

enum Shape { Circle { r: i64 }, Rect { w: i64, h: i64 }, Dot }

// Works for any struct: one print per field, with its name.
fn show_fields<T>(v: T&) {
    const for <N, A> in fields<T> { print("  ", N, " = ", v.A); }
}

// Fields without a declared default are the required ones.
fn required<T>() {
    const for <N, A> in fields<T> { const if !has_default<A> { print("  required: ", N); } }
}

// A match whose arms are generated, one per variant.
fn describe<T>(value: T) {
    match value {
        const for <N, V> in variants<T> {
            V v => {
                print("  a ", N);
                const for <F, A> in fields<V> { print("    ", F, " = ", v.A); }
            },
        },
    }
}

fn main() {
    var p = Point { x: 2, y: 3, label: "pt" };
    print("Point:");
    show_fields(p);
    var c = Config { name: "server", .. };
    print("Config:");
    show_fields(c);
    required<Config>();

    print("Shapes:");
    // A variant literal has the variant's own type (Shape.Rect); an array
    // of Shape gives values of the enum type, which `variants` needs.
    let shapes: Shape[2] = [Shape.Rect { w: 3, h: 4 }, Shape.Dot];
    for s in shapes { describe(s); }

    print("Defaults per type:");
    const for <U> in types<i8, u16, f32, bool> { print("  ", default<U>()); }
}
