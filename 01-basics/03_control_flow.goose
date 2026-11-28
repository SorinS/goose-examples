// Control flow: if, match, loops, guard, block and defer.
//
// Teaches: `if`, `match` and blocks are expressions (so there is no ternary
// operator); the loop forms; `guard` for early exits; `block` as a target
// for `break` with a value; `defer` for cleanup.
//
//   goose run 01-basics/03_control_flow.goose

let GROUND = 0;
let SHALLOW = 1;
let DEEP = 4;
let LAVA = 7;

// match over integers: literals, named constants, half-open ranges, lists.
fn terrain(t: i64) -> const u8[:] {
    match t {
        GROUND => "ground",
        SHALLOW..DEEP => "water",
        LAVA, 10..12 => "hot",
        _ => "rock",
    }
}

fn classify(hp: i64) -> const u8[:] {
    // `if` as a value: every branch gives one, and a final `else` is required.
    if hp > 50 { "healthy" } else if hp > 0 { "hurt" } else { "down" }
}

var depth = 0;

fn visit(name: const u8[:]) {
    depth++;
    defer depth--; // runs on every way out of this function
    print("  visiting ", name, " at depth ", depth);
}

fn main() {
    print(classify(80), " ", classify(10), " ", classify(0));
    for t in [0, 2, 7, 11, 20] { print("terrain ", t, ": ", terrain(t)); }

    // Loops: ranges are half-open; `for i in n` is 0..n.
    var line: u8[>..] = [];
    for i in 3 { format(line, i, " "); }
    for i in 10..13 { format(line, i, " "); }
    print("ranges: ", line);

    var xs: i64[>..] = [1, 2, 3];
    for &x in xs { x *= 10; } // `&x` binds by reference: the mutation form
    for x, i in xs { print("xs[", i, "] = ", x); }

    var n = 0;
    while n < 3 { n++; }
    let found = loop {
        n += 7;
        if n % 5 == 0 { break n; } // `break` can carry the loop's value
    };
    print("while ended at 3, loop found ", found);

    // guard: the rest of the block runs only where the condition holds.
    for i in 6 {
        guard i % 2 == 0; // in a loop body: skip to the next iteration
        print("even ", i);
    }

    // block gives `break` a target without a loop: a chain of checks
    // that bails out with a value.
    let alive = true;
    let hp = 0;
    let verdict = block {
        guard alive else { break "gone"; }
        guard hp > 0 else { break "dead"; }
        "standing"
    };
    print("verdict: ", verdict);

    // defer: cleanup next to the thing it cleans up.
    visit("a");
    print("depth after visit: ", depth);
    {
        defer print("block done (deferred)");
        print("in the block");
    }
}
