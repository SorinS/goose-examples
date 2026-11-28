// Option: every function, in fixed mode (a typed Option<i64>), in variable
// mode with a fixed-size value (what the constructors return), and in
// variable mode with an owned string.

import fun from "../pkgs/fun";
import fun.option;
import tv;

struct Point { x: i64, y: i64 }

fn half(n: i64) -> fun::Option<i64>.. {
    if n % 2 == 0 { return fun::some(n / 2); }
    return fun::none<i64>();
}
fn half_fixed(n: i64) -> fun::Option<i64> {
    if n % 2 == 0 { return fun::some(n / 2); }
    return fun::none<i64>();
}
fn plus1(n: i64) -> i64 { n + 1 }
fn label(n: i64) -> u8[] { if n > 10 { return "big"; } return "small"; }

fn constructors() {
    let a: fun::Option<i64> = fun::some(42);
    let n: fun::Option<i64> = fun::none<i64>();
    tv::check("some is_present", a.is_present());
    tv::check("none is_absent", n.is_absent());
    tv::check("tuple ok", fun::equal(fun::tuple_to_option(42, true), a));
    tv::check("tuple not ok", fun::equal(fun::tuple_to_option(42, false), n));
    tv::check("emptyable 0", fun::emptyable_to_option(0).is_none());
    tv::check("emptyable 42", fun::equal(fun::emptyable_to_option(42), a));
    tv::check("emptyable struct zero", fun::emptyable_to_option(Point { x: 0, y: 0 }).is_none());
    tv::check("emptyable struct", fun::emptyable_to_option(Point { x: 0, y: 1 }).is_some());
    var target = 42;
    let p: i64? = target;
    let q: i64? = null;
    tv::check("pointer", fun::equal(fun::pointer_to_option(p), a));
    tv::check("pointer null", fun::equal(fun::pointer_to_option(q), n));
    target = 7;
    tv::check("pointer copies", fun::pointer_to_option(p).or_else(0) == 7);
    let d = default<fun::Option<i64>>();
    tv::check("zero value is None", d.is_none());
}

// Every reader on one Option, in whichever mode it has.
fn readers(what: const u8[:], o, want_some: bool, want: i64) {
    tv::check(what, o.is_present() == want_some);
    tv::check(what, o.is_some() == want_some);
    tv::check(what, o.is_absent() != want_some);
    tv::check(what, o.is_none() != want_some);
    tv::check_int(what, o.size(), if want_some { 1 } else { 0 });
    let v, ok = o.get();
    tv::check(what, ok == want_some);
    tv::check_int(what, v, if want_some { want } else { 0 });
    tv::check_int(what, o.or_else(-1), if want_some { want } else { -1 });
    tv::check_int(what, o.or_empty(), if want_some { want } else { 0 });
    if want_some { tv::check_int(what, o.must_get(), want); }
    var seen = 0;
    o.for_each() { seen += it; };
    tv::check_int(what, seen, if want_some { want } else { 0 });
    fn on_some(x: i64) -> i64 { x * 10 }
    tv::check_int(what, fun::match_with(o, on_some) { -5 }, if want_some { want * 10 } else { -5 });
    tv::check_int(what, fun::fold(o, on_some) { -5 }, if want_some { want * 10 } else { -5 });
    tv::check(what, fun::equal(o, o));
}

fn higher_order(what: const u8[:], o, want_some: bool, want: i64) {
    // map to the same type, another fixed type, an owned string
    tv::check_int(what, o.map() { it + 1 }.or_else(-1), if want_some { want + 1 } else { -1 });
    tv::check(what, o.map() { it * 0.5 }.or_else(-1.0) == (if want_some { want as f64 * 0.5 } else { -1.0 }));
    let s = o.map(label);
    tv::check_str(what, s.or_else("none"), if !want_some { "none" } else if want > 10 { "big" } else { "small" });
    tv::check_int(what, o.map_value(plus1).or_else(-1), if want_some { want + 1 } else { -1 });
    tv::check_int(what, o.map_none() { fun::some(99) }.or_else(-1), if want_some { want } else { 99 });
    tv::check(what, o.map_none() { fun::none<i64>() }.is_some() == want_some);
    // flat_map with a block, a function returning variable mode, and one
    // returning fixed mode
    tv::check_int(what, o.flat_map() { fun::some(it * 3) }.or_else(-1), if want_some { want * 3 } else { -1 });
    let h = o.flat_map(half);
    tv::check_int(what, h.or_else(-1), if want_some && want % 2 == 0 { want / 2 } else { -1 });
    let hf = o.flat_map(half_fixed);
    tv::check(what, fun::equal(hf, h));
    // chains
    let c = o.map(plus1).map(plus1).flat_map(half).map_value(plus1);
    tv::check_int(what, c.or_else(-1), if want_some && want % 2 == 0 { (want + 2) / 2 + 1 } else { -1 });
}

fn owned() {
    let s = fun::some<u8[]>("hello");
    let n = fun::none<u8[]>();
    tv::check("owned is_some", s.is_some() && n.is_none());
    tv::check_int("owned size", s.size() + n.size(), 1);
    tv::check_str("owned or_else", s.or_else("x"), "hello");
    tv::check_str("owned none or_else", n.or_else("x"), "x");
    tv::check_str("owned must_get", s.must_get(), "hello");
    tv::check_int("owned map len", s.map() { it.len }.or_else(-1), 5);
    tv::check_int("owned none map", n.map() { it.len }.or_else(-1), -1);
    var total = 0;
    s.for_each() { total += it.len; };
    tv::check_int("owned for_each", total, 5);
    fn len_of(x) -> i64 { x.len }
    tv::check_int("owned match_with", fun::match_with(s, len_of) { -1 }, 5);
    tv::check_int("owned fold none", fun::fold(n, len_of) { -1 }, -1);
    let up = s.map_value() { let t: u8[] = "HELLO"; t };
    tv::check_str("owned map_value", up.or_else(""), "HELLO");
    // a variable-mode temporary does not bind to a reader's reference: a let
    let filled = n.map_none() { fun::some<u8[]>("filled") };
    tv::check_str("owned map_none", filled.or_else(""), "filled");
    let flat = s.flat_map() { fun::some<u8[]>("x") };
    tv::check_str("owned flat_map", flat.or_else(""), "x");
    let again = fun::some<u8[]>("hello");
    tv::check("owned equal", fun::equal(s, again) && !fun::equal(s, n));
}

fn main() {
    constructors();
    let fixed:      fun::Option<i64> = fun::some(42);
    let fixed_none: fun::Option<i64> = fun::none<i64>();
    let var_some = fun::some(42);
    let var_none = fun::none<i64>();
    let odd: fun::Option<i64> = fun::some(7);
    readers("fixed some", fixed, true, 42);
    readers("fixed none", fixed_none, false, 0);
    readers("variable some", var_some, true, 42);
    readers("variable none", var_none, false, 0);
    higher_order("fixed some", fixed, true, 42);
    higher_order("fixed none", fixed_none, false, 0);
    higher_order("fixed odd", odd, true, 7);
    higher_order("variable some", var_some, true, 42);
    higher_order("variable none", var_none, false, 0);
    owned();
    tv::done("option");
}
