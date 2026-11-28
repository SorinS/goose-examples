// Variable-size elements: compact and walkable, but not indexable.
//
// Teaches: when array elements have variable size (strings, records with
// u8[] or varint fields, variable-mode enums), the array is packed with
// no pointers and no per-element allocation, but where element i starts
// depends on every element before it. Such an array is *sequential*: you
// iterate it, you cannot index it. To get both, keep a second array of
// references beside it (an index), and index or sort that.
//
//   goose run 02-memory-model/09_sequential_arrays.goose

import std;

struct Entry { name: u8[varint], score: varint }

fn main() {
    var log: Entry[>..] = [];
    // An index: one reference per entry, pushed alongside. push returns a
    // reference to the new element, and elements never move.
    var by_pos: (Entry&)[>..] = [];
    by_pos.push(log.push(Entry { name: "ada", score: 36 }));
    by_pos.push(log.push(Entry { name: "grace", score: 45 }));
    by_pos.push(log.push(Entry { name: "linus", score: 20 }));
    by_pos.push(log.push(Entry { name: "barbara", score: 41 }));

    for e in log { print("walk: ", e.name, " ", e.score); }
    // print(log[1]);
    //   error: arrays of variable-size elements cannot be indexed, only
    //   iterated; for random access, keep your own array of references to them (§3.3)
    print("by index: ", by_pos[1].name);

    // Sort the index, not the data: the records stay packed where they are.
    sort(by_pos) { a, b => a.score > b.score };
    for e, i in by_pos { print(i + 1, ". ", e.name, " (", e.score, ")"); }

    print(bytes_of(log).len, " bytes for 4 records, names included");
}
