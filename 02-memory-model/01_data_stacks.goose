// Data stacks: where values live, and why "freeing" costs one store.
//
// Teaches: there is no malloc, GC, reference counting or destructors.
// Fixed-size values live on the native stack; everything else (strings,
// growable arrays) lives on one of a few *data stacks* the compiler sets
// up, is owned by the variable that declares it, and is released all at
// once when that variable's scope ends. A resizable array always sits on
// top of its own stack, so it grows by a pointer bump and never moves,
// which means references into it stay valid however much you push.
//
//   goose run 02-memory-model/01_data_stacks.goose
//   goose check --stacks 02-memory-model/01_data_stacks.goose   (how many stacks it needs)

struct Item { id: i32, weight: f32 }

fn main() {
    // A fresh 100 KB buffer each round. At the closing brace the stack's
    // top goes back where it was: no destructor, no free list.
    for round in 3 {
        var scratch: u8[>..] = [];
        for i in 100000 { scratch.push((i % 256) as! u8); }
        print("round ", round, ": ", scratch.len, " bytes of scratch");
    }

    // Nothing moves: a reference taken before a million pushes is still
    // good after them. (A C++ vector or a Rust Vec would have reallocated.)
    var items: Item[>..] = [];
    let first .= items.push(Item { 1, 0.5 });
    for i: i32 in 2..1000001 { items.push(Item { i, 0.0 }); }
    first.weight = 99.5;
    print(items.len, " items, first is ", items[0]);

    // Three growable arrays alive at once simply get three stacks. You
    // never name a stack; the compiler counts how many the program needs.
    var a: i64[>..] = [];
    var b: i64[>..] = [];
    var c: u8[>..]  = [];
    for i in 5 {
        a.push(i);
        b.push(i * i);
        format(c, i);
    }
    print(a, " ", b, " ", c);
}
