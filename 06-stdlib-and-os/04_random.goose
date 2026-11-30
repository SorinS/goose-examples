// Random numbers: a seeded generator, and where seeds come from.
//
// Teaches: std's `rng` is a tiny splitmix64 generator whose whole state
// is its seed. Seed it with a constant and every run, on every platform,
// draws the same numbers: good for tests, simulations and games. Seed it
// with os::random_seed() for different numbers each run.
//
// Neither is for cryptography. rng is predictable from its output, and
// random_seed() is only a seed. For keys, nonces and salts use a CSPRNG,
// such as goose-crypto's entropy (see 08-gslib-tour).
//
//   goose run 06-stdlib-and-os/04_random.goose

import std;
import os;

fn main() {
    var r = rng { 12345 }; // a fixed seed: reproducible
    var dice: i64[>..] = [];
    for i in 10 { dice.push(r.rand_range(1, 6)); } // 1..6 inclusive: six results from 1
    print("dice: ", dice);

    var hist: i64[6] = [0; 6];
    for i in 60000 { hist[r.rand_int(6)] += 1; }
    print("60000 rolls, each face within 5% of 10000: ", hist[..].all() { it > 9500 && it < 10500 });

    var deck: i64[>..] = [];
    for i in 1..11 { deck.push(i); }
    shuffle(deck, r);
    print("shuffled: ", deck);

    var line: u8[>..] = [];
    format_flt(line, r.rand_flt(), 6);
    print("a float in [0, 1): ", line);

    // A different seed every run. Its value is not printed: tests compare output.
    var live = rng { random_seed() };
    let roll = live.rand_range(1, 6);
    print("a live roll is between 1 and 6: ", roll >= 1 && roll <= 6);
}
