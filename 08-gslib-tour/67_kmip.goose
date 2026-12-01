// KMIP: a client and an in-memory key manager trade real messages.
//
// KMIP (OASIS) is how applications ask a key manager (an HSM appliance,
// Vault, a cloud KMS) to create, use and retire keys they never hold
// themselves: the application gets a unique identifier, and the key
// manager encrypts or signs by it. Messages are TTLV: every item is a
// 3-byte tag, a 1-byte type, a 4-byte length and the value padded to 8
// bytes, structures nesting items. `kmip::local` is gslib's key manager in
// memory, behind the same client calls as one over TLS (`kmip::connect`),
// so a key's whole life runs here: created, read back, activated, used,
// revoked and destroyed. The key is random; the request bytes, the
// identifiers and the results are not.
//
//   goose run 08-gslib-tour/67_kmip.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.6";
import gslib.kmip;
import gslib.kmip.client;
import gslib.kmip.local;
import gslib.kmip.messages;
import gslib.encoding.hex;

fn die<C>(c: const C&, what: const u8[:], e: i64) {
    if e != kmip::OK { print(what, ": ", kmip::describe(c, e)); exit(1); }
}

fn main() {
    var c = kmip::local("alice");
    let v, ev = kmip::negotiate(c);
    die(c, "negotiate", ev);
    print("KMIP ", v.major, ".", v.minor);

    // A Query request, built by hand, its bytes and their meaning.
    var req: u8[>..] = [];
    let m = kmip::begin_request(req, v, 1, c.cred);
    let it, p = kmip::begin_item(req, kmip::OP_QUERY, "");
    kmip::put_enum(req, kmip::TAG_QUERY_FUNCTION, kmip::QUERY_SERVER_INFORMATION);
    kmip::end_item(req, it, p);
    kmip::end(req, m);
    print("Query, ", req.len, " bytes of TTLV:");
    for i in (req.len + 31) / 32 { print("  ", hex::to_str(req[i * 32..min(req.len, i * 32 + 32)])); }
    print("first item: tag ", hex::to_str(req[..3]), ", type ", hex::to_str(req[3..4]), " (Structure), length ",
          hex::to_str(req[4..8]), " (", req.len - 8, " bytes inside)");
    var doc: kmip::Node[>..] = [];
    let r, e = kmip::decode(req, kmip::Options { .. }, doc);
    print(kmip::dump(req, doc, r));

    // An AES-256 key, made by the key manager; the client gets its id.
    var a = kmip::attrs();
    kmip::attr_enum(a, kmip::TAG_CRYPTOGRAPHIC_ALGORITHM, kmip::ALG_AES);
    kmip::attr_int(a, kmip::TAG_CRYPTOGRAPHIC_LENGTH, 256);
    kmip::attr_usage(a, kmip::USAGE_ENCRYPT | kmip::USAGE_DECRYPT);
    kmip::attr_name(a, "backup-key");
    let uid, ec = kmip::create(c, kmip::OBJ_SYMMETRIC_KEY, a);
    die(c, "create", ec);
    let tags: u32[3] = [kmip::TAG_CRYPTOGRAPHIC_ALGORITHM, kmip::TAG_CRYPTOGRAPHIC_LENGTH, kmip::TAG_STATE];
    let got, eg = kmip::get_attributes(c, uid, tags);
    die(c, "get attributes", eg);
    let alg, ok1 = kmip::get_enum(got, kmip::TAG_CRYPTOGRAPHIC_ALGORITHM);
    let bits, ok2 = kmip::get_int(got, kmip::TAG_CRYPTOGRAPHIC_LENGTH);
    let state, ok3 = kmip::get_enum(got, kmip::TAG_STATE);
    print("created \"", uid, "\": ", kmip::enum_name(kmip::TAG_CRYPTOGRAPHIC_ALGORITHM, alg), "-", bits, ", ",
          kmip::enum_name(kmip::TAG_STATE, state));

    // A key must be activated before use; then the key manager encrypts.
    let gcm = kmip::CryptoParams { alg: kmip::ALG_AES, mode: kmip::MODE_GCM, tag_length: 16 };
    let nonce: u8[12] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
    let s0, e0 = kmip::encrypt(c, uid, gcm, "attack at dawn", nonce, "");
    print("encrypt before activation: ", kmip::describe(c, e0));
    die(c, "activate", kmip::activate(c, uid));
    let sealed, es = kmip::encrypt(c, uid, gcm, "attack at dawn", nonce, "");
    die(c, "encrypt", es);
    let plain, ed = kmip::decrypt(c, uid, gcm, sealed.data, nonce, "", sealed.tag);
    die(c, "decrypt", ed);
    print("AES-GCM: ", sealed.data.len, " bytes and a ", sealed.tag.len, "-byte tag, decrypted: ", plain);
    var forged = sealed.tag;
    forged[0] ^= 1;
    let p2, ef = kmip::decrypt(c, uid, gcm, sealed.data, nonce, "", forged);
    print("with a changed tag: ", kmip::describe(c, ef));

    // Retired: revoked (no more encrypting), then destroyed.
    die(c, "revoke", kmip::revoke(c, uid, kmip::REVOKE_CESSATION_OF_OPERATION, "rotated", 0));
    let s3, e3 = kmip::encrypt(c, uid, gcm, "more", nonce, "");
    print("encrypt after revoke: ", kmip::describe(c, e3));
    die(c, "destroy", kmip::destroy(c, uid));
    let gone, e4 = kmip::get(c, uid, 0);
    print("get after destroy: ", kmip::describe(c, e4));
}
