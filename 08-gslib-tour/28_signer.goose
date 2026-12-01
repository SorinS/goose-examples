// Signers: a key held elsewhere (a TPM, an HSM, a PKCS #11 token) signing
// a certificate, with gslib never seeing the private key.
//
// Everything in gslib and goose-crypto that signs (X.509 certificates and
// CSRs, CMS, TLS and SSH handshakes, JWS and JWT, HTTP) takes the signature
// from a *signer*: a block given the key, the algorithm, the hash and the
// bytes to sign. The key it is given is a stand-in made from the public key
// alone (`x509::external_key`); the block does the signing wherever the
// real key lives. Here the "token" is a key in a global this program only
// touches inside the block, and it counts what it signs. The certificate it
// signs is self-signed, so its signature is checked with the public key in
// it, as anyone holding just the certificate would check it.
//
//   goose run 08-gslib-tour/28_signer.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import crypto.x509;
import crypto.x509.keys;
import crypto.x509.create;

// The token: its key never leaves it.
var TOKEN_KEY = x509::generate_key(x509::KEY_EC_P256);
var SIGNED = 0;

fn main() {
    // What the token tells us: its public key only.
    let spki = x509::marshal_public_key(TOKEN_KEY);
    let stand_in, ok = x509::external_key(spki);
    guard ok else { print("not a public key"); exit(1); }
    print("stand-in key: external ", x509::is_external(stand_in), ", P-256 ", stand_in.kind == x509::KEY_EC_P256);

    // A self-signed certificate, its signature made by the token.
    var t, tok = x509::template("CN=device-7,O=Example", 1800000000, 1900000000);
    guard tok else { print("bad template"); exit(1); }
    let cert, e = x509::create_certificate(t, spki, "", stand_in) { k, alg, h, data =>
        SIGNED++;
        x509::sign_data(TOKEN_KEY, alg, h, data)       // inside the token
    };
    guard e == x509::OK else { print("create_certificate: ", x509::error_text(e)); exit(1); }
    // (Its length varies by a byte or two: ECDSA signatures in DER do.)
    print("certificate made, ", SIGNED, " signature by the token");

    // Checked as a relying party would: parsed, its signature verified
    // with the key it carries.
    let c, pe = x509::parse(cert);
    guard pe == x509::OK else { print("parse: ", x509::error_text(pe)); exit(1); }
    print("subject: ", x509::subject_text(c));
    print("self-signature: ", x509::error_text(x509::check_signature(c, c)));

    // A signer that refuses (an empty signature) makes the call fail.
    let none, e2 = x509::create_certificate(t, spki, "", stand_in) { k, alg, h, data =>
        var refused: u8[>..] = [];
        refused
    };
    print("a token that refuses: ", x509::error_text(e2));
}
