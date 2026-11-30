// Certificate requests and revocation lists: a CSR made, checked and
// issued from; then a CRL that revokes what was issued.
//
// A CSR (PKCS #10) is how a server asks a CA for a certificate: its
// subject, the names it wants, and its public key, signed with that key.
// The signature proves the applicant holds the key; the CA checks it, then
// decides by its own policy what to issue. A certificate cannot be called
// back once out, so a CA publishes a CRL: a signed list of the serial
// numbers it has revoked, with when and why. A relying party checks the
// CRL is the CA's and current, then looks the certificate up.
//
// The keys are random, so nothing made from them is printed; the times
// and serial numbers are fixed, so they are.
//
//   goose run 08-gslib-tour/45_csr_crl.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.x509;
import crypto.bignum;
import crypto.x509.keys;
import crypto.x509.create;
import crypto.x509.verify;
import crypto.x509.crl;

let NOW: i64 = 1800000000;   // 2027-01-15 08:00 UTC: the clock for every step
let DAY: i64 = 86400;

fn fail(what: const u8[:], e: i64) { print(what, ": ", x509::error_text(e)); exit(1); }

fn main() {
    // The applicant: a key, and a request for two names.
    let key = x509::generate_key(x509::KEY_ED25519);
    let subject, oks = x509::name_der("CN=shop.example.com,O=Example\\, Inc.,C=US");
    var san: u8[..4096] = [];
    x509::add_dns(san, "shop.example.com");
    x509::add_dns(san, "pay.example.com");
    let csr, ec = x509::create_csr(subject, san, key);
    guard oks && ec == x509::OK else { fail("create_csr", ec); }

    // The CA: parse the request, check its signature, read what it asks.
    let r, er = x509::parse_csr(csr);
    guard er == x509::OK else { fail("parse_csr", er); }
    print("request for ", x509::name_text(r.der, r.subject), ", signature ", x509::error_text(x509::check_csr(r)));
    for n in x509::csr_dns_names(r) { print("  DNS name ", n); }
    var bad = copy(csr);
    bad[bad.len - 10] ^= 1;                                    // a byte of the signature
    let br, ep0 = x509::parse_csr(bad);
    var ebr = ep0;
    if ebr == x509::OK { ebr = x509::check_csr(br); }
    print("changed request: ", x509::error_text(ebr));

    // The CA's own certificate, then one issued for the request: subject,
    // names and key from the CSR, serial 0x1001 and dates from the CA.
    let ca_key = x509::generate_key(x509::KEY_ED25519);
    var ct, okc = x509::template("CN=Example CA,O=Example", NOW - DAY, NOW + 365 * DAY);
    ct.is_ca = true;
    ct.key_usage = x509::KU_KEY_CERT_SIGN | x509::KU_CRL_SIGN;
    let ca, eca = x509::create_certificate(ct, x509::marshal_public_key(ca_key), "", ca_key);
    guard okc && eca == x509::OK else { fail("CA", eca); }
    var t, okt = x509::template("", NOW, NOW + 90 * DAY);
    t.serial.append([0x10, 0x01]);
    t.subject.clear();                                          // template("") holds an empty name
    t.subject.append(r.der[r.subject.start..r.subject.end]);
    t.san.append(r.der[r.san.off..r.san.end]);
    t.key_usage = x509::KU_DIGITAL_SIGNATURE;
    t.ext_key_usage = x509::EKU_SERVER_AUTH;
    let cert, ei = x509::create_certificate(t, r.der[r.spki.start..r.spki.end], ca, ca_key);
    guard okt && ei == x509::OK else { fail("issue", ei); }
    let c, e1 = x509::parse(cert);
    let cac, e2 = x509::parse(ca);
    print("issued serial ", x509::serial_hex(c), " to ", x509::subject_text(c), ", by ", x509::issuer_text(c));
    print("chain for pay.example.com: ", x509::error_text(x509::verify_chain(cert, "", ca, NOW + 60, "pay.example.com")));

    // CRL number 1, before anything is revoked; CRL number 2 a day later,
    // listing serial 1001 (key compromise). Each is good for a week.
    let crl1, ec1 = x509::create_crl(ca, ca_key, [], NOW, NOW + 7 * DAY, 1);
    var entries: x509::Revoked[>..] = [];
    entries.push(x509::Revoked { serial: [0x10, 0x01], time: NOW + DAY - 3600, reason: x509::REASON_KEY_COMPROMISE });
    let crl2, ec2 = x509::create_crl(ca, ca_key, entries, NOW + DAY, NOW + 8 * DAY, 2);
    guard ec1 == x509::OK && ec2 == x509::OK else { fail("create_crl", ec2); }

    // The relying party reads CRL 2 back and checks it.
    let p, ep = x509::parse_crl(crl2);
    guard ep == x509::OK else { fail("parse_crl", ep); }
    print("CRL number ", p.crl_number, ", this update ", p.this_update, ", next ", p.next_update, ", from the CA: ",
          x509::error_text(x509::check_crl(p, cac, NOW + DAY)));
    let listed, reason = x509::crl_lookup(p, c);
    print("serial 1001 listed: ", listed, ", reason ", reason, " (key compromise is ", x509::REASON_KEY_COMPROMISE, ")");
    print("status with CRL 1: ", x509::error_text(x509::revocation_status(c, cac, crl1, NOW + 3600)));
    print("status with CRL 2: ", x509::error_text(x509::revocation_status(c, cac, crl2, NOW + DAY)));
    print("CRL 2 after its next update: ", x509::error_text(x509::check_crl(p, cac, NOW + 9 * DAY)));
}
