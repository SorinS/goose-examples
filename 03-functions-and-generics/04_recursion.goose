// Recursion: opt-in, annotated, and free of growable locals across the call.
//
// Teaches: the entry of every recursive cycle is a `recursive fn` with a
// fully written signature. No function in the cycle may hold a growable
// (non-fixed) local while it calls back into the cycle, because every
// activation would need a data stack of its own. Scratch in a block that
// ends before the call is fine; anything that must outlive the call is
// owned outside and passed in by reference.
//
//   goose run 03-functions-and-generics/04_recursion.goose

import std;

// fn count(n: i64) -> i64 { if n == 0 { 0 } else { 1 + count(n - 1) } }
//   error: recursive call cycle through count, which is not declared
//   `recursive fn` (§7.8)

recursive fn fact(n: i64) -> u64 { if n <= 1 { 1 } else { n as u64 * fact(n - 1) } }

// A tree in one grow-only array, linked by 4-byte self-relative offsets.
struct Node { key: i32, left: Node&<u32>?, right: Node&<u32>? }

fn insert(pool: Node[>..]&, key: i32) {
    if pool.len == 0 {
        pool.push(Node { key: key });
        return;
    }
    var cur .= pool[0];
    loop {
        if key < cur.key {
            let l = cur.left;
            if l {
                cur .= l;
                continue;
            }
            cur.left .= pool.push(Node { key: key });
            return;
        }
        let r = cur.right;
        if r {
            cur .= r;
            continue;
        }
        cur.right .= pool.push(Node { key: key });
        return;
    }
}

// The output array is owned by the caller and passed down.
recursive fn in_order(n: Node&, out: i32[>..]&) {
    let l = n.left;
    if l { in_order(l, out); }
    out.push(n.key);
    let r = n.right;
    if r { in_order(r, out); }
}

recursive fn show(n: Node&, depth: i64) {
    {
        // Scratch whose scope ends before the recursive calls: allowed.
        var line: u8[>..] = [];
        for i in depth { line.append("  "); }
        format(line, n.key);
        print(line);
    }
    // var label: u8[>..] = [];   (here, alive across the calls below)
    //   error: show calls into its recursive cycle while non-fixed-size
    //   local label (declared at ...) is in scope (§7.8): end its scope
    //   before the call
    let l = n.left;
    if l { show(l, depth + 1); }
    let r = n.right;
    if r { show(r, depth + 1); }
}

recursive fn height(n: Node?) -> i64 {
    guard n else { return 0; }
    let a = height(n.left);
    let b = height(n.right);
    return 1 + max(a, b);
}

fn main() {
    print("20! = ", fact(20));
    var pool: Node[>..] = [];
    for k in [50, 30, 70, 20, 40, 60, 80, 35] { insert(pool, k as i32); }
    var keys: i32[>..] = [];
    in_order(pool[0], keys);
    print("in order: ", keys);
    print("height ", height(pool[0]));
    show(pool[0], 0);
}
