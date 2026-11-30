// PKCS #12: a private key and its certificate in one password-protected
// file, written, read back, and refused under the wrong password.
//
// A .p12 (or .pfx) file is how browsers, Windows, macOS's keychain and
// Java move a key together with its certificates. The key is encrypted
// with a key derived from the password (PBKDF2, then AES-256-CBC), and an
// HMAC keyed from the same password covers the whole file, so a wrong
// password or a changed byte fails before anything is used.
// `pkcs12_encode` writes what openssl 3 writes by default; `pkcs12_decode`
// returns the key as PKCS #8 and the certificates as DER back to back.
//
// The salts are random, so the file differs each run; what is printed is
// what was read back and checked.
//
//   goose run 08-gslib-tour/46_pkcs12.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.x509;
import crypto.bignum;
import crypto.x509.keys;
import crypto.x509.create;
import crypto.x509.pkcs12;

let NOW: i64 = 1800000000;   // 2027-01-15 08:00 UTC

fn main() {
    // A key and a self-signed certificate for it, serial 0x2a.
    let key = x509::generate_key(x509::KEY_EC_P256);
    var t, okt = x509::template("CN=alice@example.com,O=Example", NOW, NOW + 365 * 86400);
    t.serial.append([0x2a]);
    t.key_usage = x509::KU_DIGITAL_SIGNATURE;
    let cert, ec = x509::create_certificate(t, x509::marshal_public_key(key), "", key);
    guard okt && ec == x509::OK else { print("certificate: ", x509::error_text(ec)); exit(1); }

    // Bundle them under a password (2048 PBKDF2 iterations, the default).
    let pkcs8 = x509::marshal_pkcs8(key);
    let pfx, ee = x509::pkcs12_encode(pkcs8, cert, "correct horse");
    guard ee == x509::OK else { print("pkcs12_encode: ", x509::error_text(ee)); exit(1); }
    print("wrote a .p12 holding a P-256 key and one certificate");

    // Read it back: the same key, the same certificate.
    let key_der, certs, ed = x509::pkcs12_decode(pfx, "correct horse");
    guard ed == x509::OK else { print("pkcs12_decode: ", x509::error_text(ed)); exit(1); }
    let c, epc = x509::parse(certs);
    print("read back: key the same ", key_der == pkcs8, ", certificate the same ", certs == cert);
    print("certificate ", x509::subject_text(c), ", serial ", x509::serial_hex(c));

    // The key works and belongs to the certificate: sign, verify.
    let k, okk = x509::parse_private_key(key_der);
    let alg, h = x509::default_sig(k.kind);
    let sig, oks = x509::sign(k, alg, h, "proof of possession");
    guard okk && oks else { print("the key read back does not sign"); exit(1); }
    print("signature by the key verifies with the certificate: ",
          x509::error_text(x509::verify_with(c, alg, h, 0, "proof of possession", sig)));

    // A wrong password fails the MAC: nothing is decrypted.
    let k2, c2, e2 = x509::pkcs12_decode(pfx, "correct horse!");
    print("wrong password: ", x509::error_text(e2));
    // So does any changed byte, even with the right password.
    var bad = copy(pfx);
    bad[bad.len / 2] ^= 1;
    let k3, c3, e3 = x509::pkcs12_decode(bad, "correct horse");
    print("one byte changed: ", x509::error_text(e3));
}
