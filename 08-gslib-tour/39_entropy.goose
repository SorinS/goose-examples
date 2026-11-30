// Entropy: where keys come from. goose-crypto's `entropy` package,
// against std's `rng`, and how a program can put another source in its place.
//
// A key is only as secret as the bytes it was made from. `entropy::
// random_bytes` fills a buffer from the operating system (getentropy on
// macOS, Linux and the BSDs, ProcessPrng on Windows), as Go's crypto/rand
// does; every library in goose-crypto and gslib that makes keys, nonces
// or salts draws from it. If the OS gives nothing, which a working system
// never does, it stops the program, since a key that is not random is worse
// than none; `try_random_bytes` returns false instead, for a program that
// can go on without. std's `rng` (06-stdlib-and-os/04) is a fast generator
// whose whole state is its seed: fine for simulations, but a "key" from it
// is the same for everyone who knows or guesses the seed, as shown below.
// The output prints no random bytes, only facts about them.
//
// Goose has no interfaces, but a program chooses its packages. Where the
// libraries come as separate packages (tlsgoose, x509goose and the rest),
// they `import entropy;` by name only, and the program's root file says
// where it comes from: `import entropy from "./pkgs/fixed_entropy";` in
// place of "SorinS/entropygoose@...", with a package of that name holding
// `random_bytes` and `try_random_bytes`. That is how a test gets the same
// bytes on every run, or a key comes from a TPM's or HSM's generator.
// Inside goose-crypto, as imported here, the libraries and entropy are
// one package, so they (and gslib, built on them) always use its own.
//
//   goose run 08-gslib-tour/39_entropy.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.entropy;
import gslib.encoding.hex;

fn all_zero(b: const u8[:]) -> bool {
    for x in b { if x != 0 { return false; } }
    return true;
}

fn main() {
    var key:  u8[32] = [0; 32];
    var key2: u8[32] = [0; 32];
    entropy::random_bytes(key);
    entropy::random_bytes(key2);
    print("32-byte key: all zero ", all_zero(key), ", same as a second draw ", key[..] == key2[..]);

    // try_random_bytes reports instead of stopping.
    var salt: u8[16] = [0; 16];
    guard entropy::try_random_bytes(salt) else { print("the OS gave no random bytes"); exit(1); }
    print("16-byte salt: drawn ", !all_zero(salt));

    // Any length: 8 KiB takes several getentropy calls. Every byte value
    // shows up (missing one would happen about once in 10^11 runs).
    var bulk: u8[>..] = [];
    bulk.resize(8192, 0);
    entropy::random_bytes(bulk);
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
