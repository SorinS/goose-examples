// Pipes: a value through named functions, left to right.
//
// `fun::pipe3(x, f, g, h)` is `h(g(f(x)))`, written in the order the steps
// run. The value can be anything: a number, or an Option or Result whose
// steps keep a missing value or an error flowing through. Each step is a
// function, or a nested function when it needs the caller's locals;
// Goose's function values are compile-time arguments, so a step cannot be
// a function made and returned by another function.
//
//   goose run 10-functional/04_pipes.goose
import std;
import fun from "./pkgs/fun";
import fun.option;
import fun.pipe;

fn inc(n: i64) -> i64 { n + 1 }
fn square(n: i64) -> i64 { n * n }
fn show(n: i64) -> u8[] { str("<", n, ">") }

fn half(o: fun::Option<i64>) -> fun::Option<i64>.. {
    o.flat_map() { if it % 2 == 0 { fun::some(it / 2) } else { fun::none<i64>() } }
}
fn plus10(o: fun::Option<i64>) -> fun::Option<i64>.. { o.map() { it + 10 } }

fn main() {
    print("pipe3(3, inc, square, show) = ", fun::pipe3(3, inc, square, show));
    let start: fun::Option<i64> = fun::some(40);
    print("40 halved twice, plus 10: ", fun::pipe3(start, half, half, plus10).or_else(-1));
    print("40 halved four times: ", fun::pipe4(start, half, half, half, half).or_else(-1), " (5 is odd: none)");
    var offset = 7;
    fn shift(n: i64) -> i64 { n + offset }      // a nested function uses a local
    print("pipe2(1, shift, square) = ", fun::pipe2(1, shift, square));
}
