// One resizable field per struct, and it goes last.
//
// Teaches: an ordinary struct is one contiguous value. It may end in a
// single resizable array (a "resizable tail"), which makes the whole
// struct resizable: it can then live in a variable, a parameter or a
// result, but not inside an array or in the middle of another struct.
// Growable arrays cannot be array elements either. When you need several
// growable fields, make a root struct (04_root_structs.goose), or keep
// the arrays as separate variables.
//
//   goose run 02-memory-model/03_one_resizable_per_struct.goose

// Fine: fixed fields first, one resizable array last.
struct Stack { name: u8[..8], items: i64[>..<] }

// struct Two { a: i64[>..], b: i64[>..] }
//   error: resizable field a of struct Two must be the final field;
//   use root struct for independently stored fields
//
// struct Mid { a: i64[>..], n: i64 }
//   error: resizable field a of struct Mid must be the final field; ...

// A *frozen* array (T[]) or a limited one (T[..k]) is not resizable, so a
// struct may hold any number of them, anywhere: a Rec is variable-size,
// built once, and fine as an array element.
struct Rec { name: u8[], tags: u8[..16][], score: i64 }

fn push_twice(s: Stack&, v: i64) {
    s.items.push(v);
    s.items.push(v);
}

fn main() {
    var s = Stack { name: "main", items: [] };
    push_twice(s, 7);
    s.items.push(8);
    s.items.pop();
    print(s.name, " ", s.items);

    // var stacks: Stack[>..] = [];
    //   error: array elements may not be resizable: Stack
    // var grid: i64[>..][>..] = [];
    //   error: array elements may not be resizable: i64[>..]

    // The usual answer for "a list of lists": frozen inner arrays,
    // each built once and then pushed.
    var recs: Rec[>..] = [];
    recs.push(Rec { name: "ada", tags: ["math", "engines"], score: 36 });
    recs.push(Rec { name: "grace", tags: ["cobol"], score: 45 });
    for r in recs { print(r.name, " ", r.tags, " ", r.score); }
}
