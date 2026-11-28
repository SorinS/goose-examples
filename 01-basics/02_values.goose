// Values: let, var and const; integer widths; casts; Goose's arithmetic rules.
//
// Teaches: bindings, type inference, literals that adapt to their type,
// arithmetic at the operands' own width, `as` and `as!`, Euclidean `%`,
// and wrapping unsigned math.
//
//   goose run 01-basics/02_values.goose

import std;

let SIZE = 16; // a named constant: adapts to any integer type it fits

fn main() {
    // `let` cannot be reassigned, `var` can. Types follow the name and
    // are usually inferred: an integer literal alone is an i64.
    let answer = 42;
    var count: i32 = 0;
    count += 1;
    count++; // a statement, not an expression
    print("answer ", answer, ", count ", count);

    // `let` only forbids `xs = ...`; the contents stay writable.
    // `const` makes the contents read-only too.
    let xs = [1, 2, 3];
    xs[0] = 9;
    const ys = [1, 2, 3];
    // ys[0] = 9;
    //   error: cannot assign through this path (const, or a read-only instantiation, §9.5)
    print(xs, " ", ys);

    // A literal has no type of its own: it adapts to its destination.
    let byte:  u8 = 255;
    let small: u8 = SIZE;
    print("u8 ", byte, ", SIZE as u8 ", small);

    // Arithmetic happens at the operands' width. u8 + u8 is an 8-bit add,
    // and unsigned math wraps, in every build, by definition.
    let wrapped: u8 = byte + 1;
    let widened = byte + answer; // the u8 widens into the i64
    print("255 + 1 as u8 = ", wrapped, ", as i64 = ", widened);

    // Mixed signedness of the same width never unifies silently:
    //   let a: u32 = 7; let b: i32 = 3; let c = a + b;
    //   error: operands of + have no common type: u32 and i32 (convert one with `as`)
    let a: u32 = 7;
    let b: i32 = 3;
    let c = a as i64 + b;
    print("u32 + i32 via i64 = ", c);

    // `as` narrows (range-checked under --debug); `as!` never checks,
    // for when dropping bits is the point.
    let big = 300;
    let low: u8 = big as! u8; // 300 mod 256 = 44, by design
    // Dropping a fraction changes the value too: under --debug,
    // `2.75 as i64` aborts with "as conversion changes the value".
    let f = 2.75;
    print("300 as! u8 = ", low, ", 2.75 as! i64 = ", f as! i64, ", 3.0 as i64 = ", 3.0 as i64);

    // Integers become floats implicitly; floats become integers only by a cast.
    let r: f32 = 2;
    print("an f32 from 2: ", r, ", 7 / 2.0 = ", 7 / 2.0);

    // `%` is Euclidean: the result is never negative, so `x % n` is always
    // a valid index. `/` truncates toward zero. std pairs them up.
    print("-7 % 3 = ", -7 % 3, ", -7 / 3 = ", -7 / 3);
    print("rem(-7, 3) = ", rem(-7, 3), ", div_euclid(-7, 3) = ", div_euclid(-7, 3));

    // Bit operations keep the operand's type. There are no binary
    // literals; use hex or a shift.
    var flags: u8 = 0;
    flags |= 1 << 2;
    flags |= 0x01;
    print("flags ", flags, ", bit 2 set: ", flags & 4 != 0);

    // FNV-1a: u64 arithmetic wraps on purpose.
    var h: u64 = 14695981039346656037;
    for ch in "goose" { h = (h ^ ch) * 1099511628211; }
    print("fnv1a(goose) = ", h);

    // bool is its own type: no integer-to-bool coercion. `if n { ... }` gives
    //   error: condition must be bool or an optional, got i64
    let n = 0;
    print("n is zero: ", n == 0);
}
