// Contained workers: a crash in a worker ends only that worker.
//
// Teaches: a worker started with thread_spawn_contained turns its aborts
// (failed asserts, bounds checks, abort(msg)) into a failed wait instead of
// ending the process. thread_wait(id, msg) returns false and appends the
// abort message, with its source location, to msg. Main can log it and
// carry on, or start another worker: a supervisor.
//
// (The aborting worker's message is not printed to stderr; main prints it.)
//
//   goose build -o build/contained 05-concurrency/04_contained_workers.goose && ./build/contained
//
// test: threads

import std;

thread_fn parse_worker(attempt: i64) {
    // A bug that the first two attempts hit.
    let inputs: i64[3] = [-1, 0, 42];
    let v = inputs[attempt];
    assert(v > 0);
    qput(v);
}

fn main() {
    var attempt = 0;
    var why: u8[>..] = [];
    while !thread_wait(thread_spawn_contained(parse_worker, attempt), why) {
        // Print only the message's start; it ends with a source location.
        let msg, _, _ = split_once(why, '(');
        print("attempt ", attempt, " failed: ", trim(msg));
        why.clear();
        attempt++;
    }
    print("attempt ", attempt, " succeeded with ", qget<i64>());
}
