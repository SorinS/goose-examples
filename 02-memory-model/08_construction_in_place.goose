// Built in place: results land directly where they are going.
//
// Teaches: a non-fixed value (a string, an array, a record holding them)
// is constructed directly in its final location, through any depth of
// calls: `words.push(str("w", i))` formats straight into the new element,
// and a function returning an array writes into the caller's variable.
// The flip side: while an element is being built inside an array, nothing
// may grow that same array, or the growth would land inside it.
//
//   goose run 02-memory-model/08_construction_in_place.goose

import std;

struct Item { sku: u8[varint], qty: varint, cents: varint }
struct Order { id: varint, customer: u8[varint], items: Item[varint] }

// "SKU:qty:cents;..." -> items, written straight into the field that gets them.
fn parse_items(field: const u8[:]) -> Item[>..] {
    var items: Item[>..] = [];
    each_split(field, ';') {
        let p = split(it, ':');
        let qty, ok1 = parse_int(p[1]);
        let cents, ok2 = parse_int(p[2]);
        assert(ok1 && ok2);
        items.push(Item { sku: p[0], qty: qty, cents: cents });
    };
    return items;
}

fn audit(log: Order[>..]&) -> i64 {
    log.push(Order { id: 0, customer: "audit", items: [] });
    return log.len;
}

fn main() {
    var words: u8[][>..] = [];
    for i in 3 { words.push(str("word", i)); } // no temporary string, no copy
    print(words);

    var book: Order[>..] = [];
    book.push(Order { id: 1001, customer: "alice", items: parse_items("SKU-441:2:1999;SKU-7:1:500") });
    book.push(Order { id: 1002, customer: "bob", items: parse_items("SKU-9:3:250") });
    for o in book {
        var t = 0;
        for it in o.items { t += it.qty * it.cents; }
        print(o.customer, " owes ", t, " cents over ", o.items.len, " items");
    }
    // Every byte of both orders is in one block, with no pointers:
    print(bytes_of(book).len, " bytes for the whole order book");

    // book.push(Order { id: audit(book), customer: "x", items: [] });
    //   error: cannot call audit, which grows book: the element pushed into
    //   book is still under construction, and the growth would land inside
    //   it (§1.3)
    // Do the growing first, then build:
    let n = audit(book);
    book.push(Order { id: n, customer: "x", items: [] });
    var count = 0;
    for o in book { count++; }
    print(count, " orders");
}
