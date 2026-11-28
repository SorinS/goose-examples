// Pools: lifetimes that do not nest.
//
// Teaches: most data lives as long as a scope, and scope exit frees it.
// For things created and dropped in any order (cache entries, game
// objects, graph nodes) the standard library has slot_pool<T>: a root
// struct with an `items` array and a freelist. `free(i)` does not release
// memory; it marks a slot for reuse. Every slot stays a valid, typed
// value, so a stale reference reads the slot's new occupant: a logic
// bug like a stale index, never a memory-safety bug.
//
//   goose run 02-memory-model/10_pools.goose

import slot_pool;

struct Job { id: i32, priority: i32 }

fn main() {
    var pool = slot_pool<Job> {};
    let a = pool.alloc_index(Job { 1, 5 });
    let b = pool.alloc_index(Job { 2, 3 });
    let c .= pool.alloc_ref(Job { 3, 9 }); // or get a reference to the slot
    print("slots ", pool.items.len, ": ", pool.items);

    pool.free(a); // slot a goes on the freelist
    let d = pool.alloc_index(Job { 4, 1 }); // and is reused here
    print("job 4 reused slot ", d, " (job 1 had slot ", a, "); still ", pool.items.len, " slots");

    c.priority = 10; // references into the pool stay valid
    print("slot of c: ", pool.items.index_of(c), ", items ", pool.items);
    print("b is still ", pool.items[b]);
}
