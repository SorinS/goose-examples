// OpenPGP: make a key, sign a document, verify it with the public key only.
//
// A `Keyring` is a root struct holding keys; functions take it by
// reference and name a key by its index. The signer generates an Ed25519
// key (with a Curve25519 encryption subkey, as gpg makes them), signs a
// document as a cleartext message (readable text with the signature
// below it), and exports only the public key. The verifier, with a
// keyring holding nothing but that public key, checks the message, and
// refuses it once a word is changed. Everything is gpg-compatible; the
// key is made fresh on every run and never printed.
//
//   goose run 08-gslib-tour/21_openpgp.goose
import std;
import gslib from "SorinS/gslib@9d0d5a486819dee9a37344e5eabf9ba6f1109973";
import gslib.crypto.openpgp;
import gslib.crypto.openpgp.armor;
import gslib.crypto.openpgp.keyring;
import gslib.crypto.openpgp.keygen;
import gslib.crypto.openpgp.message;

fn check(what: const u8[:], e: i64) {
    guard e == openpgp::OK else { abort(str(what, ": ", openpgp::error_text(e))); }
}

fn main() {
    // The signer's side.
    var mine = openpgp::Keyring { .. };
    check("generate", openpgp::generate_key(mine, "Example Signer <signer@example.com>"));
    let me = openpgp::find_key(mine, "signer@example.com", true);
    print("key made for \"", openpgp::primary_uid(mine, me), "\"");

    let doc = "Release 1.0 is out.\nThe tarball's SHA-256 is in SHA256SUMS.\n";
    var signed: u8[>..] = [];
    check("sign", openpgp::sign_cleartext(mine, me, doc, signed, openpgp::WriteOptions { .. }));
    print("cleartext message starts: ", signed[..34]);

    var public: u8[>..] = [];
    check("export", openpgp::export_public(mine, me, public, true));
    print("public key block: ", find(public, "PRIVATE") < 0, " (no private part)");

    // The verifier's side: only the public key.
    var theirs = openpgp::Keyring { .. };
    check("import", openpgp::add_keys(theirs, public));
    var m = openpgp::Message { .. };
    print("verified: ", openpgp::error_text(openpgp::verify_cleartext(theirs, signed, m)), ", text \"",
          trim(m.data), "\"");

    // A changed word breaks the signature.
    var forged: u8[>..] = [];
    format_replaced(forged, signed, "1.0", "1.1");
    var m2 = openpgp::Message { .. };
    print("altered message: ", openpgp::error_text(openpgp::verify_cleartext(theirs, forged, m2)));
}
