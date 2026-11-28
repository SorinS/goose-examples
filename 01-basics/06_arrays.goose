// Arrays: a family of types that differ in what can happen to their size.
//
// Teaches: fixed arrays T[k], frozen arrays T[], limited arrays T[..k] and
// T[..], the resizable grow-only T[>..] and grow-shrink T[>..<], and slices
// T[:], the view every function takes.
//
//   T[k]     fixed size, known at compile time          a 4x4 matrix, a table
//   T[]      sized once at construction, then frozen    finished data
//   T[..k]   room for k, holds 0..k; fixed-size itself  a small list inside a struct
//   T[..]    the same, with the capacity picked at run time
//   T[>..]   resizable, grow-only: the workhorse        arenas, builders, pools
//   T[>..<]  resizable, grow and shrink                 stacks, queues, heaps
//   T[:]     a view (pointer + count) of any of these   function parameters
//
//   goose run 01-basics/06_arrays.goose

import std;

// A slice parameter accepts every array kind, with nothing copied.
fn total(xs: i64[:]) -> i64 {
    var t = 0;
    for x in xs { t += x; }
    return t;
}

fn main() {
    var fixed: i64[4] = [1, 2, 3, 4];
    let zeros:  f64[8] = [0.0; 8]; // the fill form [value; count]
    let frozen: i64[]  = [7, 8, 9];
    print(fixed, " ", zeros.len, " ", frozen);

    // Limited: a capacity, a length that moves within it. Pushing past
    // the capacity aborts instead of reallocating.
    var small: i64[..4] = [];
    small.push(10);
    small.push(20);
    print("small ", small, " len ", small.len, " cap ", small.cap);
    var sized: i64[..] = [..16]; // capacity 16 chosen now, length 0
    sized.push(1);
    print("sized len ", sized.len, " cap ", sized.cap);

    // Grow-only: push returns a reference to the new element.
    var grow: i64[>..] = [];
    for i in 6 { grow.push(i * i); }
    grow.append([100, 200]);
    print("grow ", grow);

    // Grow-shrink: the one that pops.
    var stack: i64[>..<] = [];
    stack.push(1);
    stack.push(2);
    stack.push(3);
    let top = stack.pop();
    print("popped ", top, ", left ", stack);

    // Slices: ranges are half-open; ^k counts from the end.
    print("total(fixed)=", total(fixed), " total(grow)=", total(grow),
          " total(grow[1..4])=", total(grow[1..4]), " total(grow[^2..])=", total(grow[^2..]));

    // A slice views the array itself, so it sees later writes.
    let view: const i64[:] = fixed;
    fixed[0] = 99;
    print("view[0] after fixed[0] = 99: ", view[0]);

    // Equality is structural, even across kinds.
    print("stack == [1, 2]: ", stack[..] == [1, 2]);

    // The library works on slices too: sort, reverse, contains, sum ...
    var nums: i64[>..] = [5, 3, 9, 1, 7];
    sort(nums);
    print("sorted ", nums, ", has 9: ", nums.contains(9), ", sum ", sum(nums));
    sort(nums) { a, b => a > b }; // a block says "a goes before b"
    print("descending ", nums);

    // Arrays of arrays: an array of strings is one contiguous block.
    var names: u8[][>..] = [];
    for i in 3 { names.push(str("name", i)); }
    for n in names { print("  ", n); }
    // print(names[0]) would not compile:
    //   error: arrays of variable-size elements cannot be indexed, only
    //   iterated; for random access, keep your own array of references to them
    // With fixed-size elements, u8[..16][>..], indexing works:
    var fixed_names: u8[..16][>..] = [];
    fixed_names.push("ada");
    fixed_names.push("grace");
    print("fixed_names[1] = ", fixed_names[1]);
}
