// Shared nothing: each worker has its own copy of the globals.
//
// Teaches: Goose threads never share mutable memory, so there are no
// locks, atomics or data races in Goose code. A worker gets a copy of the
// globals it uses, taken when it is spawned; writing its copy does not
// change main's. Everything that crosses between threads (arguments and
// queue messages) must be flat: no references or slices inside.
//
//   goose build -o build/shared 05-concurrency/03_shared_nothing.goose && ./build/shared
//
// test: threads

var counter = 100;
var greeting: u8[>..]; // flat: a growable array of bytes holds no references

struct Report { seen: i64, after: i64, len: i64 }

thread_fn bump() {
    let seen = counter;
    counter += 1000; // the worker's own copy
    greeting.append(" (changed in the worker)");
    qput(Report { seen: seen, after: counter, len: greeting.len });
}

// A message with a slice inside cannot cross:
//   struct Msg { text: const u8[:] }   ...   qput(Msg { text: "hi" });
//   error: queue elements must be flat (§11.2), not Msg
//
// Nor can a worker reach a global that holds references:
//   var names: u8[:][>..];  ... used inside a thread_fn:
//   error: thread programs may access only flat globals, and `let` globals
//   whose references lead only to static data (§11.2): names holds
//   references and is a var (reached from thread_fn ...)

fn main() {
    greeting.append("hello");
    counter += 1; // 101: the worker will copy this value
    thread_wait(thread_spawn(bump));
    let r = qget<Report>();
    print("worker saw ", r.seen, ", set its copy to ", r.after, ", its greeting is ", r.len, " bytes");
    print("main still has counter ", counter, " and greeting '", greeting, "'");
}
