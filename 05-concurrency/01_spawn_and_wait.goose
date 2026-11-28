// Threads: thread_fn, thread_spawn and thread_wait.
//
// Teaches: a worker is a `thread_fn`. The compiler builds it and
// everything it calls as a separate program with its own data stacks and
// its own copies of the globals it uses. thread_spawn(worker, args...)
// starts one and returns an id; thread_wait(id) waits for it to finish.
// Arguments must be *flat* (no references or slices at any depth), since
// they are copied into the worker.
//
// Threads need a real C compiler: build natively. (`goose run` uses the
// in-process TinyCC backend, which cannot place thread-local storage and
// says "JIT mode does not support threads yet".)
//
//   goose build -o build/spawn 05-concurrency/01_spawn_and_wait.goose && ./build/spawn
//
// test: threads

struct Answer { worker: i64, value: u64 }

// Sum of i*i for i in [lo, hi): some work for each thread to do.
fn sum_squares(lo: i64, hi: i64) -> u64 {
    var t: u64 = 0;
    for i in lo..hi { t += (i * i) as u64; }
    return t;
}

thread_fn square_worker(id: i64, lo: i64, hi: i64) {
    qput(Answer { worker: id, value: sum_squares(lo, hi) }); // hand the result back
}

fn main() {
    let workers = 4;
    let chunk = 250000;
    var ids: i64[>..] = [];
    for w in workers { ids.push(thread_spawn(square_worker, w, w * chunk, (w + 1) * chunk)); }
    for id in ids { thread_wait(id); }

    // Workers finish in any order; collect, then report in a fixed order.
    var parts: u64[4] = [0; 4];
    for w in workers {
        let a = qget<Answer>();
        parts[a.worker] = a.value;
    }
    var total: u64 = 0;
    for p, w in parts {
        print("worker ", w, ": ", p);
        total += p;
    }
    print("total ", total, ", single-threaded ", sum_squares(0, workers * chunk));
}
