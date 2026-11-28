// Either3, Either4 and Either5: every function on every argument, in
// fixed mode (typed) and variable mode (as the constructors return them),
// and an owned string.
// Argument k holds k * 10 + n as an i64 when it is the one held.

import fun from "../pkgs/fun";
import fun.either3;
import fun.either4;
import fun.either5;
import tv;

// --- Either3 ------------------------------------------------------------
fn e3_f1(x: i64) -> i64 { x + 1000 }
fn e3_f2(x: i64) -> i64 { x + 2000 }
fn e3_f3(x: i64) -> i64 { x + 3000 }

fn e3_fixed(k: i64) {
    let what = "either3 fixed";
    if k == 1 {
        let e: fun::Either3<i64, i64, i64> = fun::either3_arg1<i64, i64>(13);
        e3_checks(what, e, 1);
    }
    if k == 2 {
        let e: fun::Either3<i64, i64, i64> = fun::either3_arg2<i64, i64>(23);
        e3_checks(what, e, 2);
    }
    if k == 3 {
        let e: fun::Either3<i64, i64, i64> = fun::either3_arg3<i64, i64>(33);
        e3_checks(what, e, 3);
    }
}

fn e3_variable(k: i64) {
    let what = "either3 variable";
    if k == 1 {
        let e = fun::either3_arg1<i64, i64>(13);
        e3_checks(what, e, 1);
    }
    if k == 2 {
        let e = fun::either3_arg2<i64, i64>(23);
        e3_checks(what, e, 2);
    }
    if k == 3 {
        let e = fun::either3_arg3<i64, i64>(33);
        e3_checks(what, e, 3);
    }
}

fn e3_checks(what: const u8[:], e, k: i64) {
    let v = k * 10 + 3;
    tv::check(what, e.is_arg1() == (k == 1));
    let g1, ok1 = e.get_arg1();
    tv::check(what, ok1 == (k == 1) && g1 == (if k == 1 { v } else { 0 }));
    tv::check_int(what, e.arg1_or_else(-1), if k == 1 { v } else { -1 });
    tv::check_int(what, e.arg1_or_empty(), if k == 1 { v } else { 0 });
    if k == 1 { tv::check_int(what, e.must_arg1(), v); }
    let m1 = e.map_arg1() { it * 0.5 };
    tv::check(what, m1.arg1_or_else(-1.0) == (if k == 1 { v * 0.5 } else { -1.0 }));
    tv::check(what, m1.is_arg1() == (k == 1));
    tv::check_int(what, m1.arg2_or_else(-1), if k == 2 { v } else { -1 });
    tv::check(what, e.is_arg2() == (k == 2));
    let g2, ok2 = e.get_arg2();
    tv::check(what, ok2 == (k == 2) && g2 == (if k == 2 { v } else { 0 }));
    tv::check_int(what, e.arg2_or_else(-1), if k == 2 { v } else { -1 });
    tv::check_int(what, e.arg2_or_empty(), if k == 2 { v } else { 0 });
    if k == 2 { tv::check_int(what, e.must_arg2(), v); }
    let m2 = e.map_arg2() { it * 0.5 };
    tv::check(what, m2.arg2_or_else(-1.0) == (if k == 2 { v * 0.5 } else { -1.0 }));
    tv::check(what, m2.is_arg2() == (k == 2));
    tv::check_int(what, m2.arg1_or_else(-1), if k == 1 { v } else { -1 });
    tv::check(what, e.is_arg3() == (k == 3));
    let g3, ok3 = e.get_arg3();
    tv::check(what, ok3 == (k == 3) && g3 == (if k == 3 { v } else { 0 }));
    tv::check_int(what, e.arg3_or_else(-1), if k == 3 { v } else { -1 });
    tv::check_int(what, e.arg3_or_empty(), if k == 3 { v } else { 0 });
    if k == 3 { tv::check_int(what, e.must_arg3(), v); }
    let m3 = e.map_arg3() { it * 0.5 };
    tv::check(what, m3.arg3_or_else(-1.0) == (if k == 3 { v * 0.5 } else { -1.0 }));
    tv::check(what, m3.is_arg3() == (k == 3));
    tv::check_int(what, m3.arg1_or_else(-1), if k == 1 { v } else { -1 });
    let u1, u2, u3 = e.unpack();
    tv::check_int(what, u1 + u2 + u3, v);
    tv::check_int(what, fun::match_with(e, e3_f1, e3_f2) { it + 3000 }, v + k * 1000);
    var seen = 0;
    fn s1(x: i64) { seen = x + 1; }
    fn s2(x: i64) { seen = x + 2; }
    fun::for_each(e, s1, s2) { seen = it + 3; };
    tv::check_int(what, seen, v + k);
    tv::check(what, fun::equal(e, e));
}
// --- Either4 ------------------------------------------------------------
fn e4_f1(x: i64) -> i64 { x + 1000 }
fn e4_f2(x: i64) -> i64 { x + 2000 }
fn e4_f3(x: i64) -> i64 { x + 3000 }
fn e4_f4(x: i64) -> i64 { x + 4000 }

fn e4_fixed(k: i64) {
    let what = "either4 fixed";
    if k == 1 {
        let e: fun::Either4<i64, i64, i64, i64> = fun::either4_arg1<i64, i64, i64>(14);
        e4_checks(what, e, 1);
    }
    if k == 2 {
        let e: fun::Either4<i64, i64, i64, i64> = fun::either4_arg2<i64, i64, i64>(24);
        e4_checks(what, e, 2);
    }
    if k == 3 {
        let e: fun::Either4<i64, i64, i64, i64> = fun::either4_arg3<i64, i64, i64>(34);
        e4_checks(what, e, 3);
    }
    if k == 4 {
        let e: fun::Either4<i64, i64, i64, i64> = fun::either4_arg4<i64, i64, i64>(44);
        e4_checks(what, e, 4);
    }
}

fn e4_variable(k: i64) {
    let what = "either4 variable";
    if k == 1 {
        let e = fun::either4_arg1<i64, i64, i64>(14);
        e4_checks(what, e, 1);
    }
    if k == 2 {
        let e = fun::either4_arg2<i64, i64, i64>(24);
        e4_checks(what, e, 2);
    }
    if k == 3 {
        let e = fun::either4_arg3<i64, i64, i64>(34);
        e4_checks(what, e, 3);
    }
    if k == 4 {
        let e = fun::either4_arg4<i64, i64, i64>(44);
        e4_checks(what, e, 4);
    }
}

fn e4_checks(what: const u8[:], e, k: i64) {
    let v = k * 10 + 4;
    tv::check(what, e.is_arg1() == (k == 1));
    let g1, ok1 = e.get_arg1();
    tv::check(what, ok1 == (k == 1) && g1 == (if k == 1 { v } else { 0 }));
    tv::check_int(what, e.arg1_or_else(-1), if k == 1 { v } else { -1 });
    tv::check_int(what, e.arg1_or_empty(), if k == 1 { v } else { 0 });
    if k == 1 { tv::check_int(what, e.must_arg1(), v); }
    let m1 = e.map_arg1() { it * 0.5 };
    tv::check(what, m1.arg1_or_else(-1.0) == (if k == 1 { v * 0.5 } else { -1.0 }));
    tv::check(what, m1.is_arg1() == (k == 1));
    tv::check_int(what, m1.arg2_or_else(-1), if k == 2 { v } else { -1 });
    tv::check(what, e.is_arg2() == (k == 2));
    let g2, ok2 = e.get_arg2();
    tv::check(what, ok2 == (k == 2) && g2 == (if k == 2 { v } else { 0 }));
    tv::check_int(what, e.arg2_or_else(-1), if k == 2 { v } else { -1 });
    tv::check_int(what, e.arg2_or_empty(), if k == 2 { v } else { 0 });
    if k == 2 { tv::check_int(what, e.must_arg2(), v); }
    let m2 = e.map_arg2() { it * 0.5 };
    tv::check(what, m2.arg2_or_else(-1.0) == (if k == 2 { v * 0.5 } else { -1.0 }));
    tv::check(what, m2.is_arg2() == (k == 2));
    tv::check_int(what, m2.arg1_or_else(-1), if k == 1 { v } else { -1 });
    tv::check(what, e.is_arg3() == (k == 3));
    let g3, ok3 = e.get_arg3();
    tv::check(what, ok3 == (k == 3) && g3 == (if k == 3 { v } else { 0 }));
    tv::check_int(what, e.arg3_or_else(-1), if k == 3 { v } else { -1 });
    tv::check_int(what, e.arg3_or_empty(), if k == 3 { v } else { 0 });
    if k == 3 { tv::check_int(what, e.must_arg3(), v); }
    let m3 = e.map_arg3() { it * 0.5 };
    tv::check(what, m3.arg3_or_else(-1.0) == (if k == 3 { v * 0.5 } else { -1.0 }));
    tv::check(what, m3.is_arg3() == (k == 3));
    tv::check_int(what, m3.arg1_or_else(-1), if k == 1 { v } else { -1 });
    tv::check(what, e.is_arg4() == (k == 4));
    let g4, ok4 = e.get_arg4();
    tv::check(what, ok4 == (k == 4) && g4 == (if k == 4 { v } else { 0 }));
    tv::check_int(what, e.arg4_or_else(-1), if k == 4 { v } else { -1 });
    tv::check_int(what, e.arg4_or_empty(), if k == 4 { v } else { 0 });
    if k == 4 { tv::check_int(what, e.must_arg4(), v); }
    let m4 = e.map_arg4() { it * 0.5 };
    tv::check(what, m4.arg4_or_else(-1.0) == (if k == 4 { v * 0.5 } else { -1.0 }));
    tv::check(what, m4.is_arg4() == (k == 4));
    tv::check_int(what, m4.arg1_or_else(-1), if k == 1 { v } else { -1 });
    let u1, u2, u3, u4 = e.unpack();
    tv::check_int(what, u1 + u2 + u3 + u4, v);
    tv::check_int(what, fun::match_with(e, e4_f1, e4_f2, e4_f3) { it + 4000 }, v + k * 1000);
    var seen = 0;
    fn s1(x: i64) { seen = x + 1; }
    fn s2(x: i64) { seen = x + 2; }
    fn s3(x: i64) { seen = x + 3; }
    fun::for_each(e, s1, s2, s3) { seen = it + 4; };
    tv::check_int(what, seen, v + k);
    tv::check(what, fun::equal(e, e));
}
// --- Either5 ------------------------------------------------------------
fn e5_f1(x: i64) -> i64 { x + 1000 }
fn e5_f2(x: i64) -> i64 { x + 2000 }
fn e5_f3(x: i64) -> i64 { x + 3000 }
fn e5_f4(x: i64) -> i64 { x + 4000 }
fn e5_f5(x: i64) -> i64 { x + 5000 }

fn e5_fixed(k: i64) {
    let what = "either5 fixed";
    if k == 1 {
        let e: fun::Either5<i64, i64, i64, i64, i64> = fun::either5_arg1<i64, i64, i64, i64>(15);
        e5_checks(what, e, 1);
    }
    if k == 2 {
        let e: fun::Either5<i64, i64, i64, i64, i64> = fun::either5_arg2<i64, i64, i64, i64>(25);
        e5_checks(what, e, 2);
    }
    if k == 3 {
        let e: fun::Either5<i64, i64, i64, i64, i64> = fun::either5_arg3<i64, i64, i64, i64>(35);
        e5_checks(what, e, 3);
    }
    if k == 4 {
        let e: fun::Either5<i64, i64, i64, i64, i64> = fun::either5_arg4<i64, i64, i64, i64>(45);
        e5_checks(what, e, 4);
    }
    if k == 5 {
        let e: fun::Either5<i64, i64, i64, i64, i64> = fun::either5_arg5<i64, i64, i64, i64>(55);
        e5_checks(what, e, 5);
    }
}

fn e5_variable(k: i64) {
    let what = "either5 variable";
    if k == 1 {
        let e = fun::either5_arg1<i64, i64, i64, i64>(15);
        e5_checks(what, e, 1);
    }
    if k == 2 {
        let e = fun::either5_arg2<i64, i64, i64, i64>(25);
        e5_checks(what, e, 2);
    }
    if k == 3 {
        let e = fun::either5_arg3<i64, i64, i64, i64>(35);
        e5_checks(what, e, 3);
    }
    if k == 4 {
        let e = fun::either5_arg4<i64, i64, i64, i64>(45);
        e5_checks(what, e, 4);
    }
    if k == 5 {
        let e = fun::either5_arg5<i64, i64, i64, i64>(55);
        e5_checks(what, e, 5);
    }
}

fn e5_checks(what: const u8[:], e, k: i64) {
    let v = k * 10 + 5;
    tv::check(what, e.is_arg1() == (k == 1));
    let g1, ok1 = e.get_arg1();
    tv::check(what, ok1 == (k == 1) && g1 == (if k == 1 { v } else { 0 }));
    tv::check_int(what, e.arg1_or_else(-1), if k == 1 { v } else { -1 });
    tv::check_int(what, e.arg1_or_empty(), if k == 1 { v } else { 0 });
    if k == 1 { tv::check_int(what, e.must_arg1(), v); }
    let m1 = e.map_arg1() { it * 0.5 };
    tv::check(what, m1.arg1_or_else(-1.0) == (if k == 1 { v * 0.5 } else { -1.0 }));
    tv::check(what, m1.is_arg1() == (k == 1));
    tv::check_int(what, m1.arg2_or_else(-1), if k == 2 { v } else { -1 });
    tv::check(what, e.is_arg2() == (k == 2));
    let g2, ok2 = e.get_arg2();
    tv::check(what, ok2 == (k == 2) && g2 == (if k == 2 { v } else { 0 }));
    tv::check_int(what, e.arg2_or_else(-1), if k == 2 { v } else { -1 });
    tv::check_int(what, e.arg2_or_empty(), if k == 2 { v } else { 0 });
    if k == 2 { tv::check_int(what, e.must_arg2(), v); }
    let m2 = e.map_arg2() { it * 0.5 };
    tv::check(what, m2.arg2_or_else(-1.0) == (if k == 2 { v * 0.5 } else { -1.0 }));
    tv::check(what, m2.is_arg2() == (k == 2));
    tv::check_int(what, m2.arg1_or_else(-1), if k == 1 { v } else { -1 });
    tv::check(what, e.is_arg3() == (k == 3));
    let g3, ok3 = e.get_arg3();
    tv::check(what, ok3 == (k == 3) && g3 == (if k == 3 { v } else { 0 }));
    tv::check_int(what, e.arg3_or_else(-1), if k == 3 { v } else { -1 });
    tv::check_int(what, e.arg3_or_empty(), if k == 3 { v } else { 0 });
    if k == 3 { tv::check_int(what, e.must_arg3(), v); }
    let m3 = e.map_arg3() { it * 0.5 };
    tv::check(what, m3.arg3_or_else(-1.0) == (if k == 3 { v * 0.5 } else { -1.0 }));
    tv::check(what, m3.is_arg3() == (k == 3));
    tv::check_int(what, m3.arg1_or_else(-1), if k == 1 { v } else { -1 });
    tv::check(what, e.is_arg4() == (k == 4));
    let g4, ok4 = e.get_arg4();
    tv::check(what, ok4 == (k == 4) && g4 == (if k == 4 { v } else { 0 }));
    tv::check_int(what, e.arg4_or_else(-1), if k == 4 { v } else { -1 });
    tv::check_int(what, e.arg4_or_empty(), if k == 4 { v } else { 0 });
    if k == 4 { tv::check_int(what, e.must_arg4(), v); }
    let m4 = e.map_arg4() { it * 0.5 };
    tv::check(what, m4.arg4_or_else(-1.0) == (if k == 4 { v * 0.5 } else { -1.0 }));
    tv::check(what, m4.is_arg4() == (k == 4));
    tv::check_int(what, m4.arg1_or_else(-1), if k == 1 { v } else { -1 });
    tv::check(what, e.is_arg5() == (k == 5));
    let g5, ok5 = e.get_arg5();
    tv::check(what, ok5 == (k == 5) && g5 == (if k == 5 { v } else { 0 }));
    tv::check_int(what, e.arg5_or_else(-1), if k == 5 { v } else { -1 });
    tv::check_int(what, e.arg5_or_empty(), if k == 5 { v } else { 0 });
    if k == 5 { tv::check_int(what, e.must_arg5(), v); }
    let m5 = e.map_arg5() { it * 0.5 };
    tv::check(what, m5.arg5_or_else(-1.0) == (if k == 5 { v * 0.5 } else { -1.0 }));
    tv::check(what, m5.is_arg5() == (k == 5));
    tv::check_int(what, m5.arg1_or_else(-1), if k == 1 { v } else { -1 });
    let u1, u2, u3, u4, u5 = e.unpack();
    tv::check_int(what, u1 + u2 + u3 + u4 + u5, v);
    tv::check_int(what, fun::match_with(e, e5_f1, e5_f2, e5_f3, e5_f4) { it + 5000 }, v + k * 1000);
    var seen = 0;
    fn s1(x: i64) { seen = x + 1; }
    fn s2(x: i64) { seen = x + 2; }
    fn s3(x: i64) { seen = x + 3; }
    fn s4(x: i64) { seen = x + 4; }
    fun::for_each(e, s1, s2, s3, s4) { seen = it + 5; };
    tv::check_int(what, seen, v + k);
    tv::check(what, fun::equal(e, e));
}

fn owned() {
    // an owned string: variable mode
    let e = fun::either3_arg2<i64, f64, u8[]>("two");
    tv::check("owned is_arg2", e.is_arg2() && !e.is_arg1());
    tv::check_str("owned arg2_or_else", e.arg2_or_else("x"), "two");
    tv::check_str("owned must_arg2", e.must_arg2(), "two");
    let m = e.map_arg2() { it.len };
    tv::check_int("owned map_arg2", m.arg2_or_else(-1), 3);
    let k = e.map_arg1() { it * 2 };
    tv::check_str("owned map_arg1 keeps arg2", k.arg2_or_else(""), "two");
    fn len1(x: i64) -> i64 { x }
    fn len2(x) -> i64 { x.len }
    tv::check_int("owned match_with", fun::match_with(e, len1, len2) { -1 }, 3);
    let again = fun::either3_arg2<i64, f64, u8[]>("two");
    tv::check("owned equal", fun::equal(e, again));
    // a slice is fixed-size: fixed mode
    let f: fun::Either3<i64, const u8[:], f64> = fun::either3_arg2<i64, f64>("view");
    let g = f.map_arg1() { it * 2 };
    tv::check_str("slice map_arg1 keeps arg2", g.arg2_or_else(""), "view");
    tv::check_int("slice map_arg2", f.map_arg2() { it.len }.arg2_or_else(-1), 4);
}

fn main() {
    e3_fixed(1);
    e3_variable(1);
    e3_fixed(2);
    e3_variable(2);
    e3_fixed(3);
    e3_variable(3);
    e4_fixed(1);
    e4_variable(1);
    e4_fixed(2);
    e4_variable(2);
    e4_fixed(3);
    e4_variable(3);
    e4_fixed(4);
    e4_variable(4);
    e5_fixed(1);
    e5_variable(1);
    e5_fixed(2);
    e5_variable(2);
    e5_fixed(3);
    e5_variable(3);
    e5_fixed(4);
    e5_variable(4);
    e5_fixed(5);
    e5_variable(5);
    owned();
    tv::done("either_n");
}
