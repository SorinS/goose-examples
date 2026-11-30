// ChaCha20-Poly1305: the other AEAD, and a counter as the nonce.
//
// The interface is the same shape as AES-GCM (seal, then open -> plaintext,
// ok), which is how goose-crypto's ciphers all read. ChaCha20 is fast
// without AES hardware. Its 12-byte nonce must never repeat under one key,
// and the simplest way to guarantee that for a stream of records is a
// counter that both sides keep, as TLS does.
//
//   goose run 08-gslib-tour/03_chacha20_poly1305.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.bignum;
import crypto.bignum.chacha20;
import crypto.entropy;

// A 12-byte nonce holding a 64-bit record number, big-endian.
fn counter_nonce(n: u64) -> u8[12] {
    var out: u8[12] = [0; 12];
    for i in 8 { out[11 - i] = (n >> (8 * i)) as! u8; }
    return out;
}

fn main() {
    var key: u8[32] = [0; 32];
    entropy::random_bytes(key);
    let header = "session 7";

    var sealed: u8[][>..] = [];
    var seq:    u64       = 0;
    for r in ["hello", "a second record", "and a third, rather longer"] {
        sealed.push(bignum::chacha20_poly1305_seal(key, counter_nonce(seq), header, r));
        seq++;
    }

    // The receiver counts the same way and opens each record in turn.
    seq = 0;
    for ct in sealed {
        let pt, ok = bignum::chacha20_poly1305_open(key, counter_nonce(seq), header, ct);
        print("record ", seq, ": ", ok, " \"", pt, "\"");
        seq++;
    }

    // Replaying record 0 where record 1 is expected fails: wrong nonce.
    // `sealed` holds variable-size elements, so it is walked, not indexed:
    // the loop takes the first record and stops.
    for ct in sealed {
        let pt, ok = bignum::chacha20_poly1305_open(key, counter_nonce(1), header, ct);
        print("record 0 replayed as record 1 accepted: ", ok);
        break;
    }
}
