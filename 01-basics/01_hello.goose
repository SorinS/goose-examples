// Hello, Goose: the smallest program, and the three ways to run one.
//
// Teaches: `fn main`, `print`, and the run/build/check commands.
//
//   goose run 01-basics/01_hello.goose      compile in-process and run (no C compiler needed)
//   goose build 01-basics/01_hello.goose    make a native executable beside the source
//   goose check 01-basics/01_hello.goose    typecheck only
//
// `print` takes any number of arguments of any type, renders each one as
// text, and writes them as one line. There is no format string: you list
// the pieces in order, and nothing is inserted between them.

fn main() {
    print("hello, goose");
    print("answer=", 42, " ratio=", 0.75, " yes=", 3 > 2);
    // Every value prints, not just scalars: arrays, structs, strings.
    print([1, 2, 3], " ", "bytes are text");
}
