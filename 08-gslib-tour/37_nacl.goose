// NaCl: secretbox, box and sealed boxes, as Go's x/crypto/nacl, checked
// against Go's outputs, and every changed box refused.
//
// NaCl ("salt", by Daniel Bernstein) offers a few boxes with no choices to
// get wrong. secretbox seals a message under a shared 32-byte key with
// XSalsa20-Poly1305; its 24-byte nonce is long enough to pick at random
// and send along. box is the same between two key pairs: X25519 between
// the sender's private key and the receiver's public key gives the shared
// key, so the receiver both decrypts and knows who wrote it. A sealed box
// needs only the receiver's public key: an ephemeral key pair is made per
// message and its public half travels in the box, so the sender stays
// anonymous. The argument order is NaCl's: message, nonce, then keys. The
// known answers come from goose-crypto's tests, recorded from Go's x/crypto;
// `box_seal_anonymous_with` takes the ephemeral key, for such tests only.
//
//   goose run 08-gslib-tour/37_nacl.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.bignum;
import crypto.bignum.nacl;
import gslib.encoding.hex;

fn unhex(s: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if !hex::decode(out, s) { abort("bad hex in a test vector"); }
    return out;
}

fn main() {
    // secretbox: a 31-byte message; the sealed box is 16 bytes longer,
    // the Poly1305 tag first.
    let key = unhex("d3f741cfb0b6190927f62b6950a0ead7cd1fda95c5101c90b4ae62b4a2598950");
    let nonce = unhex("e1fc31290fe1eb6aa7ded0c53e7b5c8d033785abe817929c");
    let msg = unhex("e939580e21f05b9c745fdb7679056e36cf21f68a07f66c3495b2f9485150aa");
    let sb = bignum::secretbox_seal(msg, nonce, key);
    print("secretbox ", hex::to_str(sb[..16]), "... (", msg.len, " -> ", sb.len, " bytes)");
    print("  Go's x/crypto: ", hex::to_str(sb) == "584254d73d3b646065f1bd6bcdb241a018e99df8b095eb75bbfe58edc3348a380a92dee4b2cc41d6257b763b915b38");
    var bad = copy(sb);
    bad[bad.len - 1] ^= 1;
    let p1, ok1 = bignum::secretbox_open(sb, nonce, key);
    let p2, ok2 = bignum::secretbox_open(bad, nonce, key);
    print("  opened: ", ok1 && p1 == msg, ", with one bit changed: ", ok2);

    // box: Alice (sa, pa) writes "e6BTf" to Bob (sb, pb).
    let alice_sk = unhex("2a710557923c9a32ad70ef201920912af4af88bccecbba4b864b3884b3e1e58f");
    let alice_pk = unhex("aacdd41bae7452398705399a3b29600a676c46a19280f9b9f801213892534255");
    let bob_sk = unhex("e18cd7fd22499ab13ece0e6d23c63354c57aab8f0336a0347c8ca5b3c4ddcd5d");
    let bob_pk = unhex("4d58d30ddfdb51b8025f5d9c8201fa89b7fb861f5f7cd5571947bafa04e61431");
    let bnonce = unhex("de94a6fc97ec1b7aad7d906562022694ca0561e976f0c14c");
    let bx = bignum::box_seal("e6BTf", bnonce, bob_pk, alice_sk);
    print("box ", hex::to_str(bx));
    print("  Go's x/crypto: ", hex::to_str(bx) == "19b3773f1fc07f226cb08b62969614c41644de63f9");
    let bp, bok = bignum::box_open(bx, bnonce, alice_pk, bob_sk);
    print("  Bob opens it: ", bok, " \"", bp, "\"");
    var bxbad = copy(bx);
    bxbad[0] ^= 1;
    let tb, tbok = bignum::box_open(bxbad, bnonce, alice_pk, bob_sk);
    print("  with one bit changed: ", tbok);
    let eve_pk, eve_sk = bignum::box_keypair();
    let ep, eok = bignum::box_open(bx, bnonce, alice_pk, eve_sk);
    let fp, fok = bignum::box_open(bx, bnonce, eve_pk, bob_sk);
    print("  Eve opens it: ", eok, ", Bob believes Eve wrote it: ", fok);
    // Both sides reach the same key; precompute it once for many boxes.
    let ka = bignum::box_precompute(bob_pk, alice_sk);
    let kb = bignum::box_precompute(alice_pk, bob_sk);
    print("  shared keys equal: ", ka[..] == kb[..]);

    // Sealed box to Bob: 32 bytes of ephemeral public key, 16 of tag.
    let esk = unhex("c47721f2b49b542855688391f462d1e5899c6a9d32e3eed559e456c17a2a9ea8");
    let anon = bignum::box_seal_anonymous_with("e6BTf", bob_pk, esk);
    print("sealed box ", hex::to_str(anon[..16]), "... (", anon.len, " bytes)");
    print("  Go's x/crypto: ", hex::to_str(anon) == "61b1396647acb55ed6484dfe3b6e486085761e06dde7781a270f9dd2054a97627abdf1d601ce0c06c73ac2dee4e3504dea0e7f05cb");
    // The everyday form draws the ephemeral key itself.
    let tip = bignum::box_seal_anonymous("an anonymous tip", bob_pk);
    let tp, tok = bignum::box_open_anonymous(tip, bob_pk, bob_sk);
    let xp, xok = bignum::box_open_anonymous(tip, eve_pk, eve_sk);
    print("  fresh sealed box opened by Bob: ", tok, " \"", tp, "\", by Eve: ", xok);
}
