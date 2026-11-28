// Enums: tagged unions, the only dynamic polymorphism in Goose.
//
// Teaches: variants with and without payloads, `match` (exhaustive),
// case functions (one overload per variant: a virtual call without a
// vtable), C-like enums, and the two storage modes: fixed (`Shape`, every
// value as big as the largest variant, indexable, overwritable) and
// variable (`Shape..`, each value exactly its variant's size, packed,
// and you may edit a payload in place).
//
//   goose run 01-basics/08_enums.goose

enum Shape { Circle { r: f64 }, Rect { w: f64, h: f64 }, Dot }

// A C-like enum: no payloads, one byte.
enum Color { Red, Green, Blue }

fn name(s: Shape) -> const u8[:] {
    match s {
        Circle c => if c.r > 1.0 { "big circle" } else { "circle" },
        Rect r => if r.w == r.h { "square" } else { "rectangle" },
        Dot => "dot",
    }
}

// Case functions: the call dispatches on the tag. Add a variant to Shape
// and this stops compiling until the new variant gets its own case.
fn area(s: Shape.Circle) -> f64 { 3.14159 * s.r * s.r }
fn area(s: Shape.Rect) -> f64 { s.w * s.h }
fn area(s: Shape.Dot) -> f64 { 0.0 }

fn hex(c: Color) -> const u8[:] {
    match c {
        Red => "#ff0000",
        Green => "#00ff00",
        Blue => "#0000ff",
    }
}

fn main() {
    // Fixed mode: a tag plus room for the largest payload. Indexable,
    // and an element may be overwritten with another variant.
    var shapes: Shape[>..] = [];
    shapes.push(Shape.Circle { r: 2.0 });
    shapes.push(Shape.Rect { w: 2.0, h: 3.0 });
    shapes.push(Shape.Dot);
    shapes[2] = Shape.Rect { w: 1.0, h: 1.0 };
    var total = 0.0;
    for s in shapes {
        print(name(s), " area ", area(s));
        total += area(s);
    }
    print("total area ", total);

    // An arm may list several variants (it then binds no payload).
    for s in shapes {
        let round = match s { Circle, Dot => true, Rect => false };
        print(s, " round: ", round);
    }

    // Variable mode: packed, each value its own size. You may bind a
    // payload by reference (`&r`) and edit it inside the array.
    var packed: Shape..[>..] = [];
    packed.push(Shape.Circle { r: 1.0 });
    packed.push(Shape.Rect { w: 2.0, h: 3.0 });
    packed.push(Shape.Dot);
    for s in packed {
        match s {
            Rect &r => { r.w += 1.0; },
            _ => {},
        }
    }
    print(packed, " in ", bytes_of(packed).len, " bytes (fixed mode needs 17 per value)");

    for c in [Color.Red, Color.Blue] { print(c, " ", hex(c)); }
}
