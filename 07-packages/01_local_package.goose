// Using a local package: `import name from "path";`.
//
// Teaches: the root file (the one you run) declares each package once,
// with where it comes from. A path is relative to this file and used in
// place, so you can edit the package and rerun. A git source pins a tag
// or commit and is fetched into ~/.goose/pkg the first time:
//
//   import mathx from "./pkgs/mathx";                  // a directory, here
//   import mathx from "someone/mathx@v1";              // GitHub, tag v1
//   import mathx from "github.com/someone/mathx@3f2c1a9";   // any host, a commit
//
// The declaration imports the entry module (pkgs/mathx/mathx.goose); other
// modules of the package are imported by name, `import mathx.stats;`.
// Only root files declare packages: a library that needs another
// package writes the same line, and the compiler checks the root has it,
// so a program's dependencies are flat, pinned, and listed in one place.
//
// Why pkgs/ and not ./mathx right beside this file: `import mathx.stats;`
// is looked up relative to the program's directory first, and then as a
// module of the package. With the package at ./mathx both lookups find
// the same file, and the compiler refuses the ambiguity:
//   error: mathx/stats is both a file of this package (.../mathx/stats.goose)
//   and the declared package mathx's module
//
//   goose run 07-packages/01_local_package.goose

import mathx from "./pkgs/mathx";
import mathx.stats;

fn main() {
    let a = mathx::Fraction { 1, 6 };
    let b = mathx::Fraction { 1, 3 };
    print(a, " + ", b, " = ", mathx::add(a, b));
    print(a, " * ", b, " = ", a.mul(b)); // UFCS finds mathx::mul via the type
    print("gcd(84, -36) = ", mathx::gcd(84, -36), " (mathx ", mathx::VERSION, ")");

    let samples: f64[5] = [2.0, 9.0, 4.0, 7.0, 3.0];
    print("mean ", mathx::mean(samples), ", median ", mathx::median(samples));
}
