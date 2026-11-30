// Using gslib: declaring the package, then importing only the modules you need.
//
// Teaches: gslib is an ordinary package. A program declares it once in
// its root file and imports the modules it uses; each module keeps its
// own namespace (bignum::sha256, x509::..., http::...). Only imported
// modules are compiled.
//
// gslib is built on goose-crypto, the package with the cryptography
// (bignum, asn1, x509, tls, ssh and entropy), and names it in its own
// entry file. The root file declares it as well, as `crypto` and from
// exactly the source gslib names (another source does not compile), and
// imports those modules from it: `import crypto.bignum;`.
//
// Declared from GitHub, pinned to a release tag (or a commit, by its full
// hash); the compiler fetches it once into ~/.goose/pkg, and `goose fetch`
// does that ahead of time for offline work:
//
//   import gslib from "SorinS/gslib@v0.9.6";
//   import crypto from "SorinS/goose-crypto@v0.9.5";
//
// To use a checkout on disk instead (say, to try unreleased changes),
// use a path source, relative to this file. Nothing is copied, so edits
// to the checkout show up on the next run (crypto keeps its GitHub
// source):
//
//   import gslib from "../../gslib.git";
//   import crypto from "SorinS/goose-crypto@v0.9.5";
//
// (scripts/run_all.py --gslib DIR runs every example that way.)
// gslib's C parts (sockets and a few others) are compiled with the
// system C compiler the first time they are needed, by `goose run` too.
//
//   goose run 07-packages/02_using_gslib.goose

import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.bignum;
import crypto.bignum.sha256;

fn hex(b: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    for x in b { format_uint(out, x, 16, 2, '0'); }
    return out;
}

fn main() {
    print("gslib version ", gslib::VERSION);
    let msg = "The quick brown fox jumps over the lazy dog";
    let digest = bignum::sha256(msg);
    print("sha256: ", hex(digest));
    assert(hex(digest) == "d7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592");

    // The same digest, fed in two pieces.
    var st = bignum::sha256_init();
    bignum::sha256_update(st, msg[..10]);
    bignum::sha256_update(st, msg[10..]);
    print("streamed digest matches: ", bignum::sha256_final(st)[..] == digest[..]);
}
