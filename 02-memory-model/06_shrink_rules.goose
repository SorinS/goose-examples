// Shrinking: when you may pop, clear or resize, and when the compiler says no.
//
// Teaches: a grow-only array (T[>..]) may shrink only where nothing that
// points into it is still used afterwards. The check is about liveness,
// not scope: a slice whose last use is before the clear is fine. A
// grow-shrink array (T[>..<]) shrinks freely, but references into it may
// live only in variables, never stored in fields, elements or globals.
//
//   goose run 02-memory-model/06_shrink_rules.goose

fn reset(buf: u8[>..]&) { buf.clear(); }

fn main() {
    // A scratch buffer refilled each round can hand out slices of itself:
    // every slice's last use comes before the next clear.
    var line: u8[>..] = [];
    for i in 3 {
        reset(line);
        format(line, "line ", i + 1);
        let head = line[..4];
        print(head, "|", line[4..]); // head's last use
    }

    var buf: u8[>..] = [];
    buf.append("hello world");
    let word = buf[..5];
    print(word);
    buf.clear(); // fine: word is not used after this
    buf.append("again");
    let all = buf[..];
    // buf.clear();
    //   error: cannot clear buf while all is still used: it may hold a
    //   reference or slice into it (§5.1)
    print(all);

    // A holder (here an array of slices) remembers what was stored into it.
    var holder: u8[:][>..] = [];
    holder.push(buf[..]);
    // buf.clear();
    //   error: cannot clear buf while holder is still used: a reference
    //   into it was stored there at <the push above> (§5.1)
    print(holder.len, " slice held");

    // Grow-shrink: pop as much as you like, as long as no reference
    // variable into the array is used after the pop.
    var stack: i64[>..<] = [];
    for i in 5 { stack.push(i * 10); }
    let top .= stack[4];
    print("top ", top); // last use of top
    stack.pop(); // fine
    var popped = 0;
    while stack.len > 2 { popped += stack.pop(); }
    print(stack, " popped ", popped);
    // let keep .= stack[0];  stack.pop();  print(keep);
    //   error: cannot pop stack while keep (bound at ...) is still used:
    //   it may refer into stack (§5.2)
    //
    // var refs: (i64&)[>..] = [];  refs.push(stack[0]);
    //   error: storing a reference into stack, which holds a grow-shrink
    //   array: such a reference lives in a variable, is passed down or
    //   returned, and is never stored (§5.2)
}
