// Why there are no function pointers, and what to use instead.
//
// Teaches: function values exist only at compile time. You can pass one
// down to a generic function (02_blocks_and_hofs.goose), but you cannot
// keep one in a variable, a field or an array, or return one. That is
// what lets the compiler see every call target, inline HOFs into loops,
// and know the roots of every reference (no closure can capture one).
//
// When you need "pick the behavior at run time", the idiom is data plus
// a dispatch: an enum of the possible operations, with case functions
// (one overload per variant). Adding a variant without a case is a
// compile error, which a table of function pointers would never give you.
//
//   goose run 03-functions-and-generics/03_no_stored_functions.goose

// let f = double;
//   error: function values are compile-time only and cannot be stored (§7.6)
// struct Op { f: fn(i64) -> i64 }
//   error: function value types are compile-time only and cannot be stored

enum Op { Add { n: i64 }, Mul { n: i64 }, Neg }

fn apply(op: Op.Add, x: i64) -> i64 { x + op.n }
fn apply(op: Op.Mul, x: i64) -> i64 { x * op.n }
fn apply(op: Op.Neg, x: i64) -> i64 { -x }

// A "command table" built at run time: plain data.
fn parse_op(word: const u8[:]) -> Op, bool {
    if word == "double" { return Op.Mul { n: 2 }, true; }
    if word == "inc" { return Op.Add { n: 1 }, true; }
    if word == "neg" { return Op.Neg, true; }
    return Op.Neg, false;
}

fn main() {
    var program: Op[>..] = [];
    for w in ["inc", "double", "double", "neg", "bogus"] {
        let op, ok = parse_op(w);
        if ok { program.push(op); } else { print("unknown op: ", w); }
    }
    var x = 5;
    for op in program {
        x = apply(op, x); // dispatches on the tag, like a virtual call
        print(op, " -> ", x);
    }
}
