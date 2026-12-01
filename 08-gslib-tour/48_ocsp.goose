// OCSP: ask whether one certificate is revoked; a responder answers,
// signed; the client checks who signed and what was said.
//
// A CRL lists every revoked serial; OCSP (RFC 6960) asks about one. The
// request names the certificate by a CertID: hashes of its issuer's name
// and key, and its serial number. The answer (good, revoked or unknown,
// with a validity window) is signed by the CA itself or by a responder
// the CA certified for that one job (id-kp-OCSPSigning). A client must
// check the answer is for its certificate, signed by one of those two,
// and current. Here client and responder run in one process; in real
// life the request goes by HTTP POST to the URL in the certificate.
//
// The serial numbers and times are fixed, so they are printed; the keys
// are random, so nothing signed is.
//
//   goose run 08-gslib-tour/48_ocsp.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.6";
import crypto.x509;
import crypto.bignum;
import crypto.x509.keys;
import crypto.x509.create;
import crypto.x509.verify;
import crypto.x509.crl;
import crypto.x509.ocsp;
import gslib.encoding.hex;

let NOW:     i64  = 1800000000; // 2027-01-15 08:00 UTC
let DAY:     i64  = 86400;
let REVOKED: u8[] = [0x01, 0x02];

// A certificate signed by the CA (or self-signed when ca is ""), and its key.
fn issue(subject: const u8[:], serial: u8, eku: u32, ca: const u8[:], ca_key: const x509::PrivateKey&) -> x509::Cert, x509::PrivateKey {
    let k = x509::generate_key(x509::KEY_ED25519);
    var t, ok = x509::template(subject, NOW - DAY, NOW + 90 * DAY);
    t.serial.append([0x01, serial]);
    t.is_ca = ca.len == 0;
    t.key_usage = if ca.len == 0 { x509::KU_KEY_CERT_SIGN } else { x509::KU_DIGITAL_SIGNATURE };
    t.ext_key_usage = eku;
    let der, e = x509::create_certificate(t, x509::marshal_public_key(k), ca, if ca.len == 0 { k } else { ca_key });
    let c, ep = x509::parse(der);
    guard ok && e == x509::OK && ep == x509::OK else { print(subject, ": ", x509::error_text(e)); exit(1); }
    return c, k;
}

// The responder: read the request, look the serial up, sign an answer.
fn respond(req: const u8[:], ca: const x509::Cert&, signer: const x509::Cert&, key: const x509::PrivateKey&) -> u8[>..] {
    let id, ok = x509::ocsp_parse_request(req);
    if !ok { return x509::ocsp_error_response(x509::OCSP_MALFORMED_REQUEST); }
    var t = x509::ocsp_template(x509::OCSP_GOOD, id.serial, NOW - 60);
    t.next_update = NOW + DAY;
    if id.serial[..] == REVOKED[..] {
        t.status = x509::OCSP_REVOKED;
        t.revoked_at = NOW - 3600;
        t.reason = x509::REASON_KEY_COMPROMISE;
    }
    let der, e = x509::ocsp_create_response(ca, signer, key, t, NOW, signer.der != ca.der);
    guard e == x509::OK else { print("ocsp_create_response: ", x509::error_text(e)); exit(1); }
    return der;
}

// The client: ask about c, check the answer at time `at`.
fn ask(what: const u8[:], c: const x509::Cert&, ca: const x509::Cert&, signer: const x509::Cert&, key: const x509::PrivateKey&, at: i64) {
    let r, er = x509::ocsp_parse_response(respond(x509::ocsp_create_request(c, ca), ca, signer, key));
    guard er == x509::OK else { print(what, ": ", x509::error_text(er)); exit(1); }
    let st = x509::ocsp_check_response(r, c, ca, at);
    print(what, ": ", x509::error_text(st));
    if st == x509::ERR_REVOKED { print("  revoked at ", r.revoked_at, ", reason ", r.reason, " (key compromise)"); }
}

fn main() {
    let none = x509::empty_key();                 // self-signed: no issuer key
    let ca, ca_key = issue("CN=Example CA,O=Example", 0x00, 0, "", none);
    let good, gk = issue("CN=good.example.com", 0x01, x509::EKU_SERVER_AUTH, ca.der, ca_key);
    let lost, lk = issue("CN=lost.example.com", 0x02, x509::EKU_SERVER_AUTH, ca.der, ca_key);

    // What a request holds: SHA-1 of the issuer's name and key, the serial.
    let req = x509::ocsp_create_request(good, ca);
    let id, ok = x509::ocsp_parse_request(req);
    print("request: ", req.len, " bytes, serial ", hex::to_str(id.serial), ", issuer name hash ", hex::to_str(id.name_hash));
    let r, er = x509::ocsp_parse_response(respond(req, ca, ca, ca_key));
    print("response: produced ", r.produced_at, ", this update ", r.this_update, ", next ", r.next_update);

    ask("good, signed by the CA", good, ca, ca, ca_key, NOW);
    ask("lost, signed by the CA", lost, ca, ca, ca_key, NOW);
    ask("good, checked two days on", good, ca, ca, ca_key, NOW + 2 * DAY);

    // A delegated responder: certified by the CA for OCSP signing only.
    let resp, rk = issue("CN=Example OCSP Responder", 0x03, x509::EKU_OCSP_SIGNING, ca.der, ca_key);
    ask("good, by the delegated responder", good, ca, resp, rk, NOW);
    // Wrong responders: a server certificate of the same CA, not allowed
    // to sign OCSP; and a CA of the same name with another key.
    ask("good, by a server's key", good, ca, lost, lk, NOW);
    let fake, fk = issue("CN=Example CA,O=Example", 0x00, 0, "", none);
    ask("good, by an impostor CA", good, ca, fake, fk, NOW);
}
