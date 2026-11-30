// Ed448 and X448: the Curve448 pair, signatures (RFC 8032 §7.4) and key
// agreement (RFC 7748 §6.2), each checked against its RFC.
//
// Curve448 is the larger sibling of Curve25519 (04, 06): about 224 bits
// of security instead of 128, at three to five times the cost. Ed448 keys
// are 57 bytes and signatures 114; signing is deterministic, so a fixed
// secret key and message give the RFC's signature byte for byte. Every
// Ed448 signature also carries a context string (empty by default),
// which binds it to one use: the same key and message under "foo" give
// another signature, and each verifies only with its own context. X448
// works like X25519: each side combines its private key with the other's
// public key, and both reach the same 56-byte secret.
//
//   goose run 08-gslib-tour/32_ed448_x448.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.bignum;
import crypto.bignum.ed448;
import crypto.bignum.x448;
import gslib.encoding.hex;

fn unhex(s: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if !hex::decode(out, s) { abort("bad hex in a test vector"); }
    return out;
}

fn main() {
    // RFC 8032 §7.4, "1 octet": the message is the single byte 0x03.
    let seed = unhex("c4eab05d357007c632f3dbb48489924d552b08fe0c353a0d4a1f00acda2c463afbea67c5e8d2877c5e3bc397a659949ef8021e954e0a12274e");
    let msg = unhex("03");
    let pk = bignum::ed448_public(seed);
    print("ed448 public key ", hex::to_str(pk[..16]), "... (", pk.len, " bytes)");
    print("  RFC 8032 §7.4: ", hex::to_str(pk) == "43ba28f430cdff456ae531545f7ecd0ac834a55d9358c0372bfa0c6c6798c0866aea01eb00742802b8438ea4cb82169c235160627b4c3a9480");
    let sig = bignum::ed448_sign(seed, msg);
    print("ed448 signature  ", hex::to_str(sig[..16]), "... (", sig.len, " bytes)");
    print("  RFC 8032 §7.4: ", hex::to_str(sig) == "26b8f91727bd62897af15e41eb43c377efb9c610d48f2335cb0bd0087810f4352541b143c4b981b7e18f62de8ccdf633fc1bf037ab7cd779805e0dbcc0aae1cbcee1afb2e027df36bc04dcecbf154336c19f0af7e0a6472905e799f1953d2a0ff3348ab21aa4adafd1d234441cf807c03a00");
    print("  verifies: ", bignum::ed448_verify(pk, msg, sig), ", on message 0x04: ", bignum::ed448_verify(pk, unhex("04"), sig));

    // The same key and message with the context "foo" (RFC 8032 §7.4,
    // "1 octet (with context)").
    let csig = bignum::ed448_sign(seed, msg, "foo");
    print("with context     ", hex::to_str(csig[..16]), "...");
    print("  RFC 8032 §7.4: ", hex::to_str(csig) == "d4f8f6131770dd46f40867d6fd5d5055de43541f8c5e35abbcd001b32a89f7d2151f7647f11d8ca2ae279fb842d607217fce6e042f6815ea000c85741de5c8da1144a6a1aba7f96de42505d7a7298524fda538fccbbb754f578c1cad10d54d0d5428407e85dcbc98a49155c13764e66c3c00");
    print("  verifies under \"foo\": ", bignum::ed448_verify(pk, msg, csig, "foo"), ", under no context: ",
          bignum::ed448_verify(pk, msg, csig), ", under \"bar\": ", bignum::ed448_verify(pk, msg, csig, "bar"));

    // RFC 7748 §6.2: Alice's and Bob's private keys.
    let alice = unhex("9a8f4925d1519f5775cf46b04b5800d4ee9ee8bae8bc5565d498c28dd9c9baf574a9419744897391006382a6f127ab1d9ac2d8c0a598726b");
    let bob = unhex("1c306a7ac2a0e2e0990b294470cba339e6453772b075811d8fad0d1d6927c120bb5ee8972b0d3e21374c9c921b09d1b0366f10b65173992d");
    let alice_pub = bignum::x448_base(alice);
    let bob_pub = bignum::x448_base(bob);
    print("x448 Alice's public key ", hex::to_str(alice_pub[..16]), "...");
    print("  RFC 7748 §6.2: ", hex::to_str(alice_pub) == "9b08f7cc31b7e3e67d22d5aea121074a273bd2b83de09c63faa73d2c22c5d9bbc836647241d953d40c5b12da88120d53177f80e532c41fa0");
    print("  Bob's too: ", hex::to_str(bob_pub) == "3eb7a829b0cd20f5bcfc0b599b6feccf6da4627107bdb0d4f345b43027d8b972fc3e34fb4232a13ca706dcb57aec3dae07bdc1c67bf33609");
    let s1, ok1 = bignum::x448_shared(alice, bob_pub);
    let s2, ok2 = bignum::x448_shared(bob, alice_pub);
    print("x448 shared secret ", hex::to_str(s1[..16]), "...");
    print("  RFC 7748 §6.2: ", ok1 && hex::to_str(s1) == "07fff4181ac6cc95ec1c16a94a0f74d12da232ce40a77552281d282bb60c0b56fd2464c335543936521c24403085d59a449a5037514a879d");
    print("  both sides agree: ", ok2 && s1[..] == s2[..]);

    // A peer key of all zeros is a low-order point: the "secret" would be
    // zero, so x448_shared reports false and the protocol must stop.
    let zero: u8[56] = [0; 56];
    let s3, ok3 = bignum::x448_shared(alice, zero);
    print("all-zero peer key accepted: ", ok3);
}
