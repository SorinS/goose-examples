// Either: one of two types, both meaningful.
//
// `fun::Either<L, R>` holds a Left or a Right; unlike Result, neither is
// "the error". Here a setting is either a number or a name. `map_left`
// and `map_right` change one side, `swap` exchanges them, `match_with`
// turns either into one value, and `for_each` runs a function for one
// side and a block for the other.
//
//   goose run 10-functional/03_either.goose
import std;
import fun from "./pkgs/fun";
import fun.either;

// A setting: a number (Right) when the text is one, else its name (Left).
fn setting(text: const u8[:]) -> fun::Either<const u8[:], i64>.. {
    let n, ok = parse_int(text);
    if ok { return fun::right<const u8[:]>(n); }
    return fun::left<i64>(text);
}

fn length(s: const u8[:]) -> i64 { s.len }

fn main() {
    let texts: (const u8[:])[3] = ["8080", "auto", "-1"];
    for text in texts {
        let s: fun::Either<const u8[:], i64> = setting(text);
        print(text, ": ", if s.is_right() { "a number" } else { "a name" },
              ", as a size: ", s.match_with(length) { it });
        fn named(n: const u8[:]) { print("  named ", n); }
        fun::for_each(s, named) { print("  numbered ", it, ", doubled ", it * 2); };
        let flipped: fun::Either<i64, const u8[:]> = s.swap();
        print("  swapped, left or 0: ", flipped.left_or_else(0));
    }
}
