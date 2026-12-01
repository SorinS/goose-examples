// Random bytes: where keys come from. goose's `os::random_bytes`, against
// std's `rng`.
//
// A key is only as secret as the bytes it was made from. `random_bytes`
// fills a buffer from the operating system (getentropy on macOS, Linux and
// the BSDs, ProcessPrng on Windows), as Go's crypto/rand does; every
// library in goose-crypto and gslib that makes keys, nonces or salts draws
// from it. It returns false if the OS gives nothing, which a working
// system never does, and then the buffer is not to be used: the libraries
// `assert` on it, since a key that is not random is worse than none, and a
// program that can go on without checks it instead. std's `rng`
// (06-stdlib-and-os/04) is a fast generator whose whole state is its seed:
// fine for simulations, but a "key" from it is the same for everyone who
// knows or guesses the seed, as shown below. The output prints no random
// bytes, only facts about them.
//
//   goose run 08-gslib-tour/39_random_bytes.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import os;
import gslib.encoding.hex;

fn all_zero(b: const u8[:]) -> bool {
    for x in b { if x != 0 { return false; } }
    return true;
}

fn main() {
    var key:  u8[32] = [0; 32];
    var key2: u8[32] = [0; 32];
    assert(random_bytes(key));
    assert(random_bytes(key2));
    print("32-byte key: all zero ", all_zero(key), ", same as a second draw ", key[..] == key2[..]);

    // Checked instead of asserted, for a program that can go on without.
    var salt: u8[16] = [0; 16];
    guard random_bytes(salt) else { print("the OS gave no random bytes"); exit(1); }
    print("16-byte salt: drawn ", !all_zero(salt));

    // Any length: 8 KiB takes several getentropy calls. Every byte value
    // shows up (missing one would happen about once in 10^11 runs).
    var bulk: u8[>..] = [];
    bulk.resize(8192, 0);
    assert(random_bytes(bulk));
    var seen: bool[256] = [false; 256];
    for b in bulk { seen[b as i64] = true; }
    var count = 0;
    for s in seen { if s { count++; } }
    print("8192 bytes: ", count, " of 256 byte values seen");

    // std's rng: the same seed, the same "key", on every run and for
    // anyone. Never for secrets.
    var r = rng { 12345 };
    var weak: u8[16] = [0; 16];
    for i in 16 { weak[i] = (rand_u64(r) >> 56) as! u8; }
    print("key from rng { 12345 }: ", hex::to_str(weak), " (every time)");
}
