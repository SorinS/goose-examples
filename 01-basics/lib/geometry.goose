// A module for 10_modules.goose. `namespace geo;` puts everything this
// file declares into the namespace `geo`: other files write geo::Pt,
// geo::manhattan(p). There is no privacy and no nesting of namespaces.

import std;

namespace geo;

struct Pt { x: i64, y: i64 }

let ORIGIN = Pt { 0, 0 };

fn manhattan(a: Pt, b: Pt) -> i64 { abs(a.x - b.x) + abs(a.y - b.y) }

// The format hook is looked up in the type's own namespace, so print(p)
// finds this from any file.
fn format(out: u8[>..]&, p: Pt) { format(out, "(", p.x, ",", p.y, ")"); }
