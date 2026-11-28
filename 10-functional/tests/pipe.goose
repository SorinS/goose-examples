// pipe1 to pipe10 over Options, Results, Eithers and plain values.

import fun from "../pkgs/fun";
import fun.option;
import fun.result;
import fun.either;
import fun.pipe;
import tv;

fn inc(o: fun::Option<i64>) -> fun::Option<i64>.. { o.map() { it + 1 } }
fn dbl(o: fun::Option<i64>) -> fun::Option<i64>.. { o.map() { it * 2 } }
fn halve(o: fun::Option<i64>) -> fun::Option<i64>.. { o.flat_map() { if it % 2 == 0 { fun::some(it / 2) } else { fun::none<i64>() } } }
fn to_f(o: fun::Option<i64>) -> fun::Option<f64>.. { o.map() { it * 0.5 } }
fn plus1(n: i64) -> i64 { n + 1 }
fn show(n: i64) -> u8[] { if n > 100 { return "big"; } return "small"; }
fn checked(r: fun::Result<i64, i64>) -> fun::Result<i64, i64>.. { r.flat_map() { if it > 50 { fun::err<i64>(it) } else { fun::ok<i64>(it) } } }
fn r_inc(r: fun::Result<i64, i64>) -> fun::Result<i64, i64>.. { r.map() { it + 1 } }
fn e_swap(e: fun::Either<i64, f64>) -> fun::Either<f64, i64>.. { e.swap() }
fn e_round(e: fun::Either<f64, i64>) -> fun::Either<i64, i64>.. { e.map_left() { it as! i64 } }

fn main() {
    let a: fun::Option<i64> = fun::some(10);
    let n: fun::Option<i64> = fun::none<i64>();
    tv::check_int("pipe1", fun::pipe1(a, inc).or_else(-1), 11);
    tv::check_int("pipe2", fun::pipe2(a, inc, dbl).or_else(-1), 22);
    tv::check_int("pipe3", fun::pipe3(a, inc, dbl, halve).or_else(-1), 11);
    tv::check_int("pipe3 none on an odd value", fun::pipe4(a, inc, dbl, halve, halve).or_else(-1), -1);
    tv::check_int("pipe of none", fun::pipe2(n, inc, dbl).or_else(-1), -1);
    tv::check("pipe changes the type", fun::pipe2(a, inc, to_f).or_else(-1.0) == 5.5);
    tv::check_int("pipe5", fun::pipe5(a, inc, inc, inc, inc, dbl).or_else(-1), 28);
    tv::check_int("pipe6", fun::pipe6(a, inc, inc, inc, inc, inc, inc).or_else(-1), 16);
    tv::check_int("pipe7", fun::pipe7(a, inc, inc, inc, inc, inc, inc, dbl).or_else(-1), 32);
    tv::check_int("pipe8", fun::pipe8(a, inc, inc, inc, inc, inc, inc, inc, inc).or_else(-1), 18);
    tv::check_int("pipe9", fun::pipe9(a, inc, inc, inc, inc, inc, inc, inc, inc, dbl).or_else(-1), 36);
    tv::check_int("pipe10", fun::pipe10(a, inc, inc, inc, inc, inc, inc, inc, inc, inc, inc).or_else(-1), 20);
    // plain values, and another type at the end
    tv::check_int("plain", fun::pipe3(1, plus1, plus1, plus1), 4);
    tv::check_str("plain to a string", fun::pipe2(100, plus1, show), "big");
    // Results
    let r: fun::Result<i64, i64> = fun::ok<i64>(49);
    tv::check_int("result pipe", fun::pipe2(r, r_inc, checked).or_else(-1), 50);
    tv::check_int("result pipe error", fun::pipe3(r, r_inc, r_inc, checked).error(), 51);
    // Eithers
    let e: fun::Either<i64, f64> = fun::right<i64>(2.5);
    tv::check_int("either pipe", fun::pipe2(e, e_swap, e_round).left_or_else(-1), 2);
    tv::done("pipe");
}
