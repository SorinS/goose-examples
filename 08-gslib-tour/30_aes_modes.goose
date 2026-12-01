// AES modes: CBC and CTR against SP 800-38A, CMAC (RFC 4493) and CCM
// (SP 800-38C), and why CBC or CTR alone is not enough.
//
// AES by itself encrypts one 16-byte block; a mode turns it into a cipher
// for messages. CBC chains each block into the next and takes whole
// blocks (`pkcs7_pad` makes them); CTR encrypts a counter and XORs the
// result into the data, so it takes any length. Neither notices a change:
// a tampered ciphertext decrypts "fine" to other bytes, and in CTR a bit
// flipped in the ciphertext flips the same bit of the plaintext, which an
// attacker can aim. CMAC is a MAC made from AES; CCM joins CTR and a
// CBC-MAC into an AEAD, like GCM (02), and refuses a changed message.
// The modes work in place on a `var` buffer, with a key that `aes_init`
// expands once. The CTR vector is SP 800-38A's F.5.1 (checked with
// openssl); the others are in goose-crypto's tests.
//
//   goose run 08-gslib-tour/30_aes_modes.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.8";
import crypto.bignum;
import crypto.bignum.aes;
import crypto.bignum.modes;
import crypto.bignum.cmac;
import crypto.bignum.ccm;
import gslib.encoding.hex;

fn unhex(s: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if !hex::decode(out, s) { abort("bad hex in a test vector"); }
    return out;
}

fn main() {
    // SP 800-38A's AES-128 key and its first two plaintext blocks.
    let k = bignum::aes_init(unhex("2b7e151628aed2a6abf7158809cf4f3c"));
    let pt = unhex("6bc1bee22e409f96e93d7e117393172aae2d8a571e03ac9c9eb76fac45af8e51");

    let iv = unhex("000102030405060708090a0b0c0d0e0f");
    var cbc = copy(pt);
    bignum::cbc_encrypt(k, iv, cbc);
    print("aes-128-cbc ", hex::to_str(cbc));
    print("  SP 800-38A F.2.1: ", hex::to_str(cbc) == "7649abac8119b246cee98e9b12e9197d5086cb9b507219ee95db113a917678b2");

    let counter = unhex("f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff");
    var ctr = copy(pt);
    bignum::ctr_xor(k, counter, ctr);
    print("aes-128-ctr ", hex::to_str(ctr));
    print("  SP 800-38A F.5.1: ", hex::to_str(ctr) == "874d6191b620e3261bef6864990db6ce9806f66b7970fdff8617187bb9fffdff");

    // Flip the lowest bit of the first ciphertext byte and decrypt. Both
    // "work": CBC garbles block 1 and flips the same bit in block 2, CTR
    // flips just that bit (6b becomes 6a). Nothing reports the change.
    print("plaintext   ", hex::to_str(pt));
    cbc[0] ^= 1;
    bignum::cbc_decrypt(k, iv, cbc);
    print("cbc, 1 bit  ", hex::to_str(cbc));
    ctr[0] ^= 1;
    bignum::ctr_xor(k, counter, ctr);
    print("ctr, 1 bit  ", hex::to_str(ctr));

    // CMAC, RFC 4493 example 2: a tag over one block under the same key.
    let tag = bignum::cmac(k, pt[..16]);
    print("aes-cmac    ", hex::to_str(tag));
    print("  RFC 4493 example 2: ", hex::to_str(tag) == "070a16b46b4d4144f79bdd9dd04a287c");
    print("  tag on another message accepted: ", bignum::cmac_verify(k, pt[16..], tag));

    // CCM, SP 800-38C example 1: 7-byte nonce, 8 bytes of associated
    // data, a 4-byte message and a 4-byte tag; the result is ct || tag.
    let ckey = unhex("404142434445464748494a4b4c4d4e4f");
    let nonce = unhex("10111213141516");
    let aad = unhex("0001020304050607");
    let sealed = bignum::aes_ccm_seal(ckey, nonce, aad, unhex("20212223"), 4);
    print("aes-ccm     ", hex::to_str(sealed));
    print("  SP 800-38C example 1: ", hex::to_str(sealed) == "7162015b4dac255d");
    var bad = copy(sealed);
    bad[0] ^= 1;
    let opened, ok = bignum::aes_ccm_open(ckey, nonce, aad, bad, 4);
    print("  1 bit flipped, opened: ", ok, " (", opened.len, " bytes back)");
}
