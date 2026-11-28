// Root structs: one owner for several growable arrays.
//
// Teaches: `root struct` lifts the one-resizable-field rule. Each field
// gets independent storage, so several can grow at once; all share the
// lifetime of the owning variable. The price is placement: an owner is
// only ever a local or global variable. It is passed by reference, never
// copied, returned or put inside another struct or array.
//
//   goose run 02-memory-model/04_root_structs.goose

root struct Library {
    titles: u8[][>..] = [], // grows
    years:  i64[>..]  = [], // grows too, independently
    log:    u8[>..]   = [], // and a third
    loans:  i64       = 0,
}

// Functions take the owner by reference.
fn add_book(lib: Library&, title: const u8[:], year: i64) {
    lib.titles.push(title);
    lib.years.push(year);
    format(lib.log, "added ", title, "; ");
}

fn oldest(lib: Library&) -> i64 {
    var best = lib.years[0];
    for y in lib.years { if y < best { best = y; } }
    return best;
}

fn main() {
    // Construct an owner with a literal right in its declaration.
    var lib = Library { .. };
    add_book(lib, "Dune", 1965);
    add_book(lib, "Neuromancer", 1984);
    lib.add_book("Foundation", 1951); // UFCS works on roots too
    lib.loans += 2;
    print(lib.titles.len, " books, oldest from ", lib.oldest(), ", ", lib.loans, " on loan");
    print(lib.log);

    // An unannotated binding borrows the owner.
    let same = lib;
    same.loans += 1;
    print("loans via the borrow: ", lib.loans);

    // What an owner cannot do, with the errors you get:
    // var copy_of = copy(lib);
    //   error: root owners cannot be copied; bind a reference instead
    // fn make() -> Library { ... }
    //   error: root struct Library can only be owned by a local or global
    //   variable; return a reference instead
    // fn show(l: Library) { ... }
    //   error: ... pass it by reference instead
    // var shelf: Library[4];   or   struct Shelf { lib: Library }
    //   error: ... nested root owners are not supported
}
