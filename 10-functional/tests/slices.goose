// Slices, references and index types are fixed-size, so an ADT holding
// one is held in fixed mode: every function works there. In variable
// mode, which a constructor returns until a typed destination takes it,
// every reader works too; the functions that move a payload into a new
// ADT (swap, to_either, and map_* keeping the other side) need copy,
// which Goose refuses for a slice (std's filter has the same gap).

import fun from "../pkgs/fun";
import fun.option;
import fun.result;
import fun.either;
import fun.either3;
import tv;

var table: i64[>..] = [];

fn size_word(n: i64) -> const u8[:] { if n > 9 { return "large"; } return "small"; }

fn main() {
    // Option<const u8[:]>, fixed mode
    let o: fun::Option<const u8[:]> = fun::some("view");
    tv::check_str("option or_else", o.or_else(""), "view");
    tv::check_int("option map", o.map() { it.len }.or_else(-1), 4);
    tv::check_str("option map_value", o.map_value() { it[1..] }.or_else(""), "iew");
    tv::check("option flat_map", o.flat_map() { fun::some(it.len) }.is_some());
    let v, ok = o.get();
    tv::check_str("option get", v, "view");
    tv::check("option get ok", ok);
    tv::check_str("option or_empty of none", fun::none<const u8[:]>().or_empty(), "");
    // the same in variable mode: the readers
    let w = fun::some("view");
    tv::check_str("variable option or_else", w.or_else(""), "view");
    tv::check_int("variable option map", w.map() { it.len }.or_else(-1), 4);
    tv::check("variable option equal", fun::equal(w, o));
    // Result<const u8[:], i64>, fixed mode
    let r: fun::Result<const u8[:], i64> = fun::ok<i64>("fine");
    let e = r.to_either();
    tv::check_str("result to_either", e.right_or_else(""), "fine");
    let bad: fun::Result<const u8[:], i64> = fun::err<const u8[:]>(5);
    tv::check_int("result map keeps the error", bad.map() { it.len }.error(), 5);
    // Either<const u8[:], i64>, fixed mode
    let l: fun::Either<const u8[:], i64> = fun::left<i64>("left");
    let s = l.swap();
    tv::check_str("either swap", s.right_or_else(""), "left");
    let m = l.map_right() { it * 2 };
    tv::check_str("either map_right keeps the left", m.left_or_else(""), "left");
    // a reference in an Option
    var target = 5;
    let p:  i64?              = target;
    let ro: fun::Option<i64?> = fun::some(p);
    tv::check("reference payload", ro.is_some());
    // functions returning a slice: map to a slice type, in both modes
    let i: fun::Option<i64> = fun::some(12);
    tv::check_str("map to a slice", i.map(size_word).or_else(""), "large");
    let vi = fun::some(3);
    let vw = vi.map(size_word);
    tv::check_str("variable map to a slice", vw.or_else(""), "small");
    let ni: fun::Option<i64> = fun::none<i64>();
    tv::check_str("none map to a slice", ni.map(size_word).or_else("none"), "none");
    tv::check_str("map of a slice to a slice of it", o.map() { it[..2] }.or_else(""), "vi");
    let ri: fun::Result<i64, i64> = fun::ok<i64>(10);
    tv::check_str("result map to a slice", ri.map(size_word).or_else(""), "large");
    let re: fun::Result<i64, i64> = fun::err<i64>(4);
    tv::check_int("result map to a slice keeps the error", re.map(size_word).error(), 4);
    let li: fun::Either<i64, f64> = fun::left<f64>(1);
    tv::check_str("either map_left to a slice", li.map_left(size_word).left_or_else(""), "small");
    let e3: fun::Either3<i64, f64, bool> = fun::either3_arg1<f64, bool>(20);
    tv::check_str("either3 map_arg1 to a slice", e3.map_arg1(size_word).arg1_or_else(""), "large");
    let e3b: fun::Either3<i64, f64, bool> = fun::either3_arg3<i64, f64>(true);
    tv::check("either3 map_arg1 keeps arg3", e3b.map_arg1(size_word).arg3_or_else(false));
    // an Option of a reference, mapped
    let rm = ro.map() { if it { it + 1 } else { 0 } };
    tv::check_int("map of a reference", rm.or_else(-1), 6);
    // an index type, which has no default<T>(): map in fixed mode
    table.push(10); table.push(20); table.push(30);
    let ix: fun::Option<u32 in table> = fun::some(2 as (u32 in table));
    tv::check_int("map of an index", ix.map() { table[it] }.or_else(-1), 30);
    tv::done("slices");
}
