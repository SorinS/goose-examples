// Either: every function, in fixed mode (a typed Either<i64, f64>), in
// variable mode with fixed-size types, and with owned strings.

import fun from "../pkgs/fun";
import fun.either;
import tv;

fn to_right(n: i64) -> fun::Either<i64, f64>.. { fun::right<i64>(n * 0.5) }
fn to_right_fixed(n: i64) -> fun::Either<i64, f64> { fun::right<i64>(n * 0.5) }
fn neg(n: i64) -> i64 { -n }
fn left_len(x) -> i64 { x.len }
fn ident(x: i64) -> i64 { x }

fn constructors() {
    let l: fun::Either<i64, f64> = fun::left<f64>(42);
    let r: fun::Either<i64, f64> = fun::right<i64>(1.5);
    tv::check("left is_left", l.is_left() && !l.is_right());
    tv::check("right is_right", r.is_right() && !r.is_left());
    let z: fun::Either<i64, f64> = default<fun::Either<i64, f64>>();
    tv::check("zero value is Right(0)", z.is_right() && z.right_or_else(-1.0) == 0.0);
}

// e is Left(want_l) when is_left, else Right(want_r).
fn readers(what: const u8[:], e, is_left: bool, want_l: i64, want_r: f64) {
    tv::check(what, e.is_left() == is_left && e.is_right() != is_left);
    let l, lok = e.get_left();
    let r, rok = e.get_right();
    tv::check(what, lok == is_left && rok != is_left);
    tv::check_int(what, l, if is_left { want_l } else { 0 });
    tv::check(what, r == (if is_left { 0.0 } else { want_r }));
    if is_left { tv::check_int(what, e.must_left(), want_l); } else { tv::check(what, e.must_right() == want_r); }
    let ul, ur = e.unpack();
    tv::check(what, ul == l && ur == r);
    tv::check_int(what, e.left_or_else(-1), if is_left { want_l } else { -1 });
    tv::check(what, e.right_or_else(-1.0) == (if is_left { -1.0 } else { want_r }));
    tv::check_int(what, e.left_or_empty(), l);
    tv::check(what, e.right_or_empty() == r);
    let s = e.swap();
    tv::check(what, s.is_right() == is_left);
    tv::check_int(what, s.right_or_else(-1), if is_left { want_l } else { -1 });
    var seen = 0.0;
    fn on_left(x: i64) { seen = x as f64; }
    fun::for_each(e, on_left) { seen = it; };
    tv::check(what, seen == (if is_left { want_l as f64 } else { want_r }));
    fn left_f(x: i64) -> f64 { x as f64 * 10.0 }
    tv::check(what, fun::match_with(e, left_f) { it } == (if is_left { want_l * 10.0 } else { want_r }));
    fn right_f(x: f64) -> f64 { x * 2.0 }
    tv::check(what, fun::fold(e, right_f) { it as f64 } == (if is_left { want_l as f64 } else { want_r * 2.0 }));
}

fn higher_order(what: const u8[:], e, is_left: bool, want_l: i64, want_r: f64) {
    let ml = e.map_left() { it * 0.25 };
    tv::check(what, ml.left_or_else(-1.0) == (if is_left { want_l * 0.25 } else { -1.0 }));
    tv::check(what, ml.right_or_else(-1.0) == (if is_left { -1.0 } else { want_r }));
    let mr = e.map_right() { it > 1.0 };
    tv::check(what, mr.right_or_else(false) == (!is_left && want_r > 1.0));
    tv::check_int(what, mr.left_or_else(-1), if is_left { want_l } else { -1 });
    let fl = e.flat_map_left(to_right);
    let flf = e.flat_map_left(to_right_fixed);
    tv::check(what, fun::equal(fl, flf));
    tv::check(what, fl.is_right());
    tv::check(what, fl.right_or_else(-1.0) == (if is_left { want_l * 0.5 } else { want_r }));
    let fr = e.flat_map_right() { fun::left<f64>(it as! i64) };
    tv::check(what, fr.is_left());
    tv::check_int(what, fr.left_or_else(-1), if is_left { want_l } else { want_r as! i64 });
    let back = e.swap().swap();
    tv::check(what, fun::equal(back, e) && fun::equal(e, back));
    let c = e.map_left(neg).map_left(neg).flat_map_left(to_right);
    tv::check(what, c.right_or_else(-1.0) == (if is_left { want_l * 0.5 } else { want_r }));
}

fn owned() {
    let l = fun::left<i64, u8[]>("left");
    let r = fun::right<u8[], i64>(7);
    tv::check_str("owned left_or_else", l.left_or_else("x"), "left");
    tv::check_str("owned right's left_or_else", r.left_or_else("x"), "x");
    tv::check_str("owned must_left", l.must_left(), "left");
    let s = l.swap();
    tv::check_str("owned swap", s.right_or_else(""), "left");
    tv::check_int("owned match_with", fun::match_with(l, left_len) { it }, 4);
    tv::check_int("owned fold", fun::fold(r, ident) { it.len }, 7);
    let m = l.map_left() { it.len };
    tv::check_int("owned map_left", m.left_or_else(-1), 4);
    let n = r.map_right() { let t: u8[] = "seven"; t };
    tv::check_str("owned map_right", n.right_or_else(""), "seven");
    tv::check_int("owned map_right keeps the left", n.left_or_else("").len, 0);
    var total = 0;
    fn count(x) { total += x.len; }
    fun::for_each(l, count) { total += it; };
    tv::check_int("owned for_each", total, 4);
}

fn main() {
    constructors();
    let fl: fun::Either<i64, f64> = fun::left<f64>(42);
    let fr: fun::Either<i64, f64> = fun::right<i64>(1.5);
    let vl = fun::left<f64>(42);
    let vr = fun::right<i64>(0.5);
    readers("fixed left", fl, true, 42, 0.0);
    readers("fixed right", fr, false, 0, 1.5);
    readers("variable left", vl, true, 42, 0.0);
    readers("variable right", vr, false, 0, 0.5);
    higher_order("fixed left", fl, true, 42, 0.0);
    higher_order("fixed right", fr, false, 0, 1.5);
    higher_order("variable left", vl, true, 42, 0.0);
    higher_order("variable right", vr, false, 0, 0.5);
    owned();
    tv::done("either");
}
