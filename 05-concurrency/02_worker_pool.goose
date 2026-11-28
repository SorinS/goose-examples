// A worker pool: typed queues carry jobs out and results back.
//
// Teaches: qput(v) puts v on the queue for its type; qget<T>() takes the
// next T, blocking. There is one queue per type, so a type is a channel.
// A common shape: main queues all the jobs plus one "stop" job per
// worker, starts hardware_threads() workers, then collects one result
// per job. Results arrive in any order, so key them by job.
//
//   goose build -o build/pool 05-concurrency/02_worker_pool.goose && ./build/pool
//
// test: threads

import std;

struct Job { n: i64 }
struct Done { n: i64, steps: i64 }

// Collatz: the number of steps from n down to 1.
fn collatz_steps(start: i64) -> i64 {
    var n = start;
    var steps = 0;
    while n != 1 {
        n = if n % 2 == 0 { n / 2 } else { 3 * n + 1 };
        steps++;
    }
    return steps;
}

thread_fn worker() {
    loop {
        let job = qget<Job>();
        guard job.n > 0 else { break; } // 0 means stop
        qput(Done { n: job.n, steps: collatz_steps(job.n) });
    }
}

fn main() {
    let jobs: i64[6] = [27, 97, 871, 6171, 77031, 837799];
    let n = max(1, hardware_threads()); // varies by machine; never printed
    for j in jobs { qput(Job { n: j }); }
    for i in n { qput(Job { n: 0 }); }
    var ids: i64[>..] = [];
    for i in n { ids.push(thread_spawn(worker)); }

    var results: Done[>..] = [];
    for j in jobs { results.push(qget<Done>()); }
    for id in ids { thread_wait(id); }

    sort(results) { a, b => a.n < b.n }; // a fixed order for printing
    for r in results { print(r.n, " takes ", r.steps, " steps"); }
}
