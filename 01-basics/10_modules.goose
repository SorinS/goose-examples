// Modules and namespaces: splitting a program across files.
//
// Teaches: `import a.b;` loads the file a/b.goose (relative to the root
// file's directory, then the standard library) exactly once; it creates
// no namespace by itself. A file that says `namespace geo;` declares into
// `geo`, reached as geo::name. UFCS and the format hook follow the type
// into its namespace, so p.manhattan(q) and print(p) need no prefix.
//
// The program is compiled whole, from this root file; there is no
// separate compilation. Only the root file's `fn main` is the entry: a
// `main` in an imported file is ignored, so a runnable file can double
// as a library.
//
//   goose run 01-basics/10_modules.goose

import lib.geometry;
import lib.shout;

fn main() {
    let p = geo::Pt { -3, 4 };
    let q = geo::Pt { 2, 1 };
    print(p, " to ", q, ": ", geo::manhattan(p, q), " steps");
    print("from the origin: ", p.manhattan(geo::ORIGIN)); // UFCS finds geo::manhattan
    print(shout("modules"));
}
