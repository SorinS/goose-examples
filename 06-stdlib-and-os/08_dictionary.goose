// dictionary<K, V>: the standard hash table.
//
// Teaches: insert, get (an optional reference to the value, so you can
// update in place), update with a block, contains, remove, and iterating.
// Keys of type const u8[:] are views into text you already hold: a
// table of words copies no strings. A struct key needs a `hash`
// overload next to its ==.
//
//   goose run 06-stdlib-and-os/08_dictionary.goose

import std;
import dictionary;

struct Cell { x: i64, y: i64 }

fn hash(c: Cell) -> u64 { hash_combine(hash(c.x), hash(c.y)) }

fn main() {
    var ages = dictionary<const u8[:], i64> {};
    ages.insert("ada", 36);
    ages.insert("grace", 45);
    ages.insert("linus", 20);
    let a = ages.get("ada");
    if a { a += 1; } // a reference into the table
    print("ada is ", ages.get("ada"), ", has bob: ", ages.contains("bob"), ", count ", ages.count);
    ages.remove("linus");
    print("after remove: ", ages.count, " entries");

    // Word counting: update inserts the start value, then runs the block.
    let text = "the quick brown fox jumps over the lazy dog the end";
    var counts = dictionary<const u8[:], i64> {};
    each_word(text) { counts.update(it, 0) { it += 1; }; };
    let the = counts.get("the");
    if the { print("'the' appears ", the, " times among ", counts.count, " distinct words"); }

    // Struct keys: a set of live cells.
    var live = dictionary<Cell, bool> {};
    for p in [Cell { 0, 1 }, Cell { 1, 1 }, Cell { 2, 1 }] { live.insert(p, true); }
    print("(1,1) live: ", live.contains(Cell { 1, 1 }), ", (5,5) live: ", live.contains(Cell { 5, 5 }));

    // each visits the entries in hash order. Collect and sort for stable output.
    var keys: (const u8[:])[>..] = [];
    counts.each() { k, v => keys.push(k); };
    sort(keys) { x, y => compare(x, y) < 0 };
    print("sorted keys: ", keys);
}
