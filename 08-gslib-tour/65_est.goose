// EST: a device enrolls for a certificate with a test CA in memory.
//
// EST (RFC 7030) is how a device or server gets a certificate from an
// enterprise CA over HTTPS: GET /cacerts for the CA's certificates to
// trust, then POST a PKCS #10 CSR to /simpleenroll, authenticated (HTTP
// Basic here, or a client certificate), and the reply is the certificate
// in a "certs-only" CMS message. The CA may answer 202 with Retry-After
// while a person approves the request. `est::Server` is gslib's small CA
// for tests: `est::serve` answers one request as a server would, so the
// whole exchange runs in one program with no network; `est::enroll` does
// the client's side over HTTP. Keys are random, so only facts about the
// certificates are printed, checked against a fixed clock.
//
//   goose run 08-gslib-tour/65_est.goose
import std;
import base64;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.6";
import gslib.est;
import crypto.x509;
import crypto.x509.keys;
import crypto.x509.create;

let NOW: i64 = 1800000000;
let ENROLL = "/.well-known/est/simpleenroll";

fn fields(credentials: const u8[:]) -> u8[>..] {
    var f: u8[>..] = [];
    f.append("Content-Type: application/pkcs10\r\n");
    if credentials.len > 0 {
        var cred: u8[>..] = [];
        base64::encode(cred, credentials);
        f.append(str("Authorization: Basic ", cred, "\r\n"));
    }
    return f;
}

fn main() {
    // The CA: a key, a self-signed CA certificate, a device's credentials.
    var s = est::Server { pending: 1, retry_s: 30, .. };
    s.ca_key = x509::generate_key(x509::KEY_EC_P256);
    var t, ok = x509::template("CN=Example EST CA,O=Example", NOW - 3600, NOW + 365 * 86400);
    t.basic_constraints = true;
    t.is_ca = true;
    t.key_usage = x509::KU_KEY_CERT_SIGN | x509::KU_CRL_SIGN | x509::KU_DIGITAL_SIGNATURE;
    let ca_der, ce = x509::create_certificate(t, x509::marshal_public_key(s.ca_key), "", s.ca_key);
    guard ok && ce == x509::OK else { print(x509::error_text(ce)); exit(1); }
    s.ca_cert = copy(ca_der);
    s.user.append("device-0042");
    s.password.append("enrolment secret");

    // /cacerts: base64 of a certs-only CMS message.
    let a = est::serve(s, "GET", "/.well-known/est/cacerts", "", "", "", NOW);
    let der, okb = est::decode_base64(a.body);
    let cas, e1 = est::read_certs_only(der);
    guard okb && e1 == est::OK else { print("/cacerts: ", est::error_text(e1)); exit(1); }
    let ca = est::first_cert(cas);
    let cac, cae = x509::parse(ca);
    print("/cacerts: ", a.status, ", ", x509::subject_text(cac));

    // The device's key and CSR, then /simpleenroll three times.
    let k = x509::generate_key(x509::KEY_EC_P256);
    let subject, sok = x509::name_der("CN=device-0042");
    var san: u8[..4096] = [];
    x509::add_dns(san, "device-0042.example.org");
    let csr, cerr = x509::create_csr(subject, san, k);
    guard sok && cerr == x509::OK else { print("CSR: ", x509::error_text(cerr)); exit(1); }
    let body = est::encode_base64(csr);
    let r1 = est::serve(s, "POST", ENROLL, fields(""), body, "", NOW);
    print("/simpleenroll without credentials: ", r1.status);
    let r2 = est::serve(s, "POST", ENROLL, fields("device-0042:enrolment secret"), body, "", NOW);
    print("/simpleenroll: ", r2.status, ", ", r2.fields[..position(r2.fields, '\r')], " (held for approval)");
    let r3 = est::serve(s, "POST", ENROLL, fields("device-0042:enrolment secret"), body, "", NOW + 30);
    let der3, ok3 = est::decode_base64(r3.body);
    let certs, e3 = est::read_certs_only(der3);
    guard r3.status == 200 && ok3 && e3 == est::OK else { print("/simpleenroll: ", r3.status); exit(1); }

    // The certificate: for our key, from the CA we trust, for our name.
    let mine, found = est::issued_first(certs, x509::marshal_public_key(k));
    print("/simpleenroll: ", r3.status, ", a certificate for our key: ", found);
    let leaf = est::first_cert(mine);
    let ic, ie = x509::parse(leaf);
    print("  ", x509::subject_text(ic), ", issued by ", x509::issuer_text(ic));
    print("  chain to the CA: ", x509::error_text(x509::verify_chain(leaf, "", ca, NOW + 60, "device-0042.example.org")));
    print("  for another name: ", x509::error_text(x509::verify_chain(leaf, "", ca, NOW + 60, "device-0043.example.org")));
    print("  in 31 days: ", x509::error_text(x509::verify_chain(leaf, "", ca, NOW + 31 * 86400, "device-0042.example.org")));
}
