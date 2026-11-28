// A private CA, and verifying a certificate chain the way a TLS client does.
//
// The program makes everything it needs: a root CA, an intermediate that
// it signs, and a server certificate for www.example.com that the
// intermediate signs. `x509::verify_chain(leaf, intermediates, root, now,
// host)` then checks signatures, CA flags, validity dates and the host
// name, and returns `x509::OK` or the reason it failed. The failing cases
// matter as much as the passing one.
//
//   goose run 08-gslib-tour/10_verify_chain.goose
import std;
import os;
import gslib from "SorinS/gslib@9d0d5a486819dee9a37344e5eabf9ba6f1109973";
import gslib.crypto.x509;
import gslib.crypto.bignum;
import gslib.crypto.x509.keys;
import gslib.crypto.x509.create;
import gslib.crypto.x509.verify;

let DAY: i64 = 86400;

// A CA certificate signed by `issuer` (empty: self-signed), or abort.
fn make_ca(name: const u8[:], key: const x509::PrivateKey&, issuer: const u8[:], issuer_key: const x509::PrivateKey&,
           now: i64) -> u8[>..] {
    var t, ok = x509::template(name, now - DAY, now + 365 * DAY);
    t.is_ca = true;
    t.key_usage = x509::KU_KEY_CERT_SIGN | x509::KU_CRL_SIGN;
    let der, e = x509::create_certificate(t, x509::marshal_public_key(key), issuer, issuer_key);
    guard ok && e == x509::OK else { abort(str(name, ": ", x509::error_text(e))); }
    return der;
}

fn main() {
    let now = time_ns() / 1000000000;          // whole seconds since 1970

    let root_key = x509::generate_key(x509::KEY_EC_P256);
    let root = make_ca("CN=Example Root CA,O=Example", root_key, "", root_key, now);
    let int_key = x509::generate_key(x509::KEY_EC_P256);
    let inter = make_ca("CN=Example Issuing CA,O=Example", int_key, root, root_key, now);

    // The server's certificate: 90 days, its names in the SAN.
    let leaf_key = x509::generate_key(x509::KEY_ED25519);
    var lt, okl = x509::template("CN=www.example.com", now - 60, now + 90 * DAY);
    lt.key_usage = x509::KU_DIGITAL_SIGNATURE;
    lt.ext_key_usage = x509::EKU_SERVER_AUTH;
    x509::add_dns(lt.san, "www.example.com");
    let leaf, el = x509::create_certificate(lt, x509::marshal_public_key(leaf_key), inter, int_key);
    guard okl && el == x509::OK else { abort(str("leaf: ", x509::error_text(el))); }

    print("good chain:            ", x509::error_text(x509::verify_chain(leaf, inter, root, now, "www.example.com")));
    print("wrong host name:       ", x509::error_text(x509::verify_chain(leaf, inter, root, now, "mail.example.com")));
    print("intermediate missing:  ", x509::error_text(x509::verify_chain(leaf, "", root, now, "www.example.com")));
    print("checked in 91 days:    ",
          x509::error_text(x509::verify_chain(leaf, inter, root, now + 91 * DAY, "www.example.com")));

    // Another CA with the same name but its own key: not the trusted root.
    let other_key = x509::generate_key(x509::KEY_EC_P256);
    let impostor = make_ca("CN=Example Root CA,O=Example", other_key, "", other_key, now);
    print("impostor root trusted: ",
          x509::error_text(x509::verify_chain(leaf, inter, impostor, now, "www.example.com")));
}
