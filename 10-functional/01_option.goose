// Option: a value that may not be there, as a type instead of a flag.
//
// `fun::Option<T>` is a generic enum, `None` or `Some { value }`, from the
// fun package in pkgs/fun (fungoose). A lookup that may find nothing
// returns one; the caller says what to do with each case: `or_else` for
// a default, `map` to change a value that is there, `flat_map` for a
// step that may itself find nothing, `match_with` to turn both cases into
// one result. Every call with a block is inlined: `o.map() { it * 2 }`
// compiles to the `match` it stands for.
//
// The package is declared once, by path (chapter 7), and its modules are
// imported by name.
//
//   goose run 10-functional/01_option.goose
import std;
import fun from "./pkgs/fun";
import fun.option;

struct User { id: i64, age: i64 }

let USERS: User[3] = [User { id: 1, age: 34 }, User { id: 2, age: 17 }, User { id: 3, age: 61 }];

// The user's age, if there is such a user.
fn age_of(id: i64) -> fun::Option<i64>.. {
    for u in USERS { if u.id == id { return fun::some(u.age); } }
    return fun::none<i64>();
}

// An adult's age, if the person is one: a step that may give nothing.
fn adult(age: i64) -> fun::Option<i64>.. {
    if age >= 18 { return fun::some(age); }
    return fun::none<i64>();
}

fn main() {
    let ids: i64[4] = [1, 2, 3, 9];
    for id in ids {
        // A typed (fixed-mode) Option: its payload is a plain i64.
        let age: fun::Option<i64> = age_of(id);
        print("user ", id, ": ",
              if age.is_some() { "found" } else { "missing" },
              ", age or -1: ", age.or_else(-1),
              ", in months: ", age.map() { it * 12 }.or_else(0),
              ", adult: ", age.flat_map(adult).is_some());
    }
    // Both cases into one value.
    let a: fun::Option<i64> = age_of(2);
    fn describe(n: i64) -> const u8[:] { if n >= 18 { return "an adult"; } return "a minor"; }
    print("user 2 is ", a.match_with(describe) { "nobody" });
    let b: fun::Option<i64> = age_of(9);
    print("user 9 is ", b.match_with(describe) { "nobody" });
}
