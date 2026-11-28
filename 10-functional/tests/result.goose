// Result: every function, in fixed mode (a typed Result<i64, i64>), in
// variable mode with fixed-size types, and with an owned value and error,
// and do and try.

import fun from "../pkgs/fun";
import fun.result;
import fun.either;
import exception;
import tv;

let ENOENT: i64 = 2;

fn parse_ok() -> i64, i64 { return 42, 0; }
fn parse_bad() -> i64, i64 { return 0, ENOENT; }
fn half(n: i64) -> fun::Result<i64, i64>.. {
    if n % 2 == 0 { return fun::ok<i64>(n / 2); }
    return fun::err<i64>(99);
}
fn half_fixed(n: i64) -> fun::Result<i64, i64> {
    if n % 2 == 0 { return fun::ok<i64>(n / 2); }
    return fun::err<i64>(99);
}
fn plus1(n: i64) -> i64 { n + 1 }
fn same(x) -> u8[] { copy(x) }
fn said_ok(x) -> u8[] { "ok" }

fn constructors() {
    let a: fun::Result<i64, i64> = fun::ok<i64>(42);
    let e: fun::Result<i64, i64> = fun::err<i64>(ENOENT);
    tv::check("ok is_ok", a.is_ok() && !a.is_error());
    tv::check("err is_error", e.is_error() && !e.is_ok());
    let t: fun::Result<i64, i64> = fun::tuple_to_result(42, 0);
    tv::check("tuple ok", t == a);
    let u: fun::Result<i64, i64> = fun::tuple_to_result(7, ENOENT);
    tv::check("tuple err", u == e);
    let r1: fun::Result<i64, i64> = fun::try(parse_ok);
    tv::check("try ok", r1 == a);
    let r2: fun::Result<i64, i64> = fun::try(parse_bad);
    tv::check("try err", r2 == e);
    let z: fun::Result<i64, i64> = default<fun::Result<i64, i64>>();
    tv::check("zero value is Ok(0)", z.is_ok() && z.or_else(-1) == 0);
}

fn do_() {
    var n = 7;
    let a = fun::do<i64>() { if n > 5 { exception::throw(ENOENT); } n * 2 };
    tv::check_int("do throws", a.error(), ENOENT);
    n = 3;
    let b = fun::do<i64>() { if n > 5 { exception::throw(ENOENT); } n * 2 };
    tv::check_int("do ok", b.must_get(), 6);
    // a throw from a function the block calls
    fn deep(x: i64) -> i64 { if x < 0 { exception::throw(-x); } x }
    let c = fun::do<i64>() { deep(-9) + 1 };
    tv::check_int("do deep", c.error(), 9);
    // an owned message, and a value of another type
    let d = fun::do<u8[]>() { if n > 1 { exception::throw("too big"); } 0.5 };
    tv::check_str("do message", fun::match_with(d, said_ok) { copy(it) }, "too big");
    let f = fun::do<u8[]>() { 0.5 };
    tv::check("do f64", f.or_else(0.0) == 0.5);
}

fn readers(what: const u8[:], r, want_ok: bool, want: i64, want_err: i64) {
    tv::check(what, r.is_ok() == want_ok && r.is_error() != want_ok);
    tv::check_int(what, r.error(), if want_ok { 0 } else { want_err });
    let v, e = r.get();
    tv::check_int(what, v, if want_ok { want } else { 0 });
    tv::check_int(what, e, if want_ok { 0 } else { want_err });
    tv::check_int(what, r.or_else(-1), if want_ok { want } else { -1 });
    tv::check_int(what, r.or_empty(), if want_ok { want } else { 0 });
    if want_ok { tv::check_int(what, r.must_get(), want); }
    var seen = 0;
    r.for_each() { seen += it; };
    tv::check_int(what, seen, if want_ok { want } else { 0 });
    fn on_ok(x: i64) -> i64 { x * 10 }
    tv::check_int(what, fun::match_with(r, on_ok) { -it }, if want_ok { want * 10 } else { -want_err });
    tv::check_int(what, fun::fold(r, on_ok) { -it }, if want_ok { want * 10 } else { -want_err });
    let ei = r.to_either();
    tv::check(what, ei.is_right() == want_ok);
    tv::check_int(what, ei.right_or_else(-1), if want_ok { want } else { -1 });
    tv::check_int(what, ei.left_or_else(-1), if want_ok { -1 } else { want_err });
}

fn higher_order(what: const u8[:], r, want_ok: bool, want: i64, want_err: i64) {
    tv::check_int(what, r.map() { it + 1 }.or_else(-1), if want_ok { want + 1 } else { -1 });
    let m = r.map() { it * 0.5 };
    tv::check(what, m.or_else(-1.0) == (if want_ok { want as f64 * 0.5 } else { -1.0 }));
    tv::check_int(what, m.error(), if want_ok { 0 } else { want_err });
    tv::check_int(what, r.map_value(plus1).or_else(-1), if want_ok { want + 1 } else { -1 });
    tv::check_int(what, r.map_err() { fun::ok<i64>(it + 100) }.or_else(-1), if want_ok { want } else { want_err + 100 });
    tv::check_int(what, r.map_err() { fun::err<i64>(it + 100) }.error(), if want_ok { 0 } else { want_err + 100 });
    tv::check_int(what, r.flat_map() { fun::ok<i64>(it * 3) }.or_else(-1), if want_ok { want * 3 } else { -1 });
    let h = r.flat_map(half);
    let hf = r.flat_map(half_fixed);
    tv::check(what, fun::equal(h, hf));
    tv::check_int(what, h.or_else(-1), if want_ok && want % 2 == 0 { want / 2 } else { -1 });
    tv::check_int(what, h.error(), if !want_ok { want_err } else if want % 2 == 0 { 0 } else { 99 });
    let c = r.map(plus1).flat_map(half).map_value(plus1);
    tv::check_int(what, c.or_else(-1), if want_ok && want % 2 == 1 { (want + 1) / 2 + 1 } else { -1 });
}

fn owned() {
    let a = fun::ok<u8[], u8[]>("value");
    let e = fun::err<u8[], u8[]>("broken");
    tv::check_str("owned or_else", a.or_else("x"), "value");
    tv::check_str("owned err or_else", e.or_else("x"), "x");
    tv::check_str("owned must_get", a.must_get(), "value");
    tv::check_str("owned match_with", fun::match_with(a, same) { copy(it) }, "value");
    tv::check_str("owned match_with err", fun::match_with(e, same) { copy(it) }, "broken");
    let m = e.map() { it.len };
    tv::check_str("owned map keeps the error", fun::match_with(m, said_ok) { copy(it) }, "broken");
    let lens = a.map() { it.len };
    tv::check_int("owned map", lens.or_else(-1), 5);
    let ei = a.to_either();
    tv::check_str("owned to_either", ei.right_or_else(""), "value");
    let ee = e.to_either();
    tv::check_str("owned to_either err", ee.left_or_else(""), "broken");
    let fixed = e.map_err() { fun::ok<u8[]>(copy(it)) };
    tv::check_str("owned map_err", fixed.or_else(""), "broken");
    let f = a.flat_map() { fun::ok<u8[]>(it.len) };
    tv::check_int("owned flat_map", f.or_else(-1), 5);
    let g = e.flat_map() { fun::ok<u8[]>(it.len) };
    tv::check("owned flat_map err", g.is_error());
}

fn main() {
    constructors();
    do_();
    let fixed:     fun::Result<i64, i64> = fun::ok<i64>(42);
    let fixed_err: fun::Result<i64, i64> = fun::err<i64>(ENOENT);
    let fixed_odd: fun::Result<i64, i64> = fun::ok<i64>(7);
    let var_ok = fun::ok<i64>(42);
    let var_err = fun::err<i64>(ENOENT);
    readers("fixed ok", fixed, true, 42, 0);
    readers("fixed err", fixed_err, false, 0, ENOENT);
    readers("variable ok", var_ok, true, 42, 0);
    readers("variable err", var_err, false, 0, ENOENT);
    higher_order("fixed ok", fixed, true, 42, 0);
    higher_order("fixed odd", fixed_odd, true, 7, 0);
    higher_order("fixed err", fixed_err, false, 0, ENOENT);
    higher_order("variable ok", var_ok, true, 42, 0);
    higher_order("variable err", var_err, false, 0, ENOENT);
    owned();
    tv::done("result");
}
