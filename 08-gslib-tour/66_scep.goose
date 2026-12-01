// SCEP: a device enrolls with a test CA in memory, message by message.
//
// SCEP (RFC 8894) is the older enrollment protocol that MDM systems,
// routers and Intune still speak. It runs over plain HTTP, so it secures
// the messages themselves with CMS: the device's CSR (carrying a one-time
// challenge password) is encrypted to the CA (EnvelopedData) and signed
// with a throwaway self-signed certificate for the device's key
// (SignedData); that is a PKCSReq. The CA's CertRep is signed by the CA,
// echoes the transactionID and the device's nonce, and holds the new
// certificate enveloped to the device's key. `scep::Server` is gslib's
// small CA for tests and `scep::serve` answers one request, so the whole
// exchange runs here; `scep::enroll` does the client's side over HTTP.
// Keys and nonces are random, so only results are printed.
//
//   goose run 08-gslib-tour/66_scep.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.scep;
import crypto.x509;
import crypto.x509.keys;
import crypto.x509.create;

let NOW: i64 = 1800000000;
let PKI = "/scep?operation=PKIOperation";

// A PKCSReq for csr: enveloped to the CA, signed by the device's signer.
fn pkcs_req(csr: const u8[:], k: const x509::PrivateKey&, signer: const u8[:], ca: const u8[:]) -> u8[>..], scep::Attrs {
    let r, e = x509::parse_csr(csr);
    var a = scep::Attrs { message_type: scep::MSG_PKCS_REQ, .. };
    a.transaction_id.append(scep::transaction_id(r.der[r.spki.start..r.spki.end]));
    let n = scep::new_nonce();
    a.sender_nonce.append(n[..]);
    let msg, be = scep::build_message(a, csr, ca, x509::CMS_AES128_CBC, k, signer, 256);
    guard e == x509::OK && be == scep::OK else { print("PKCSReq: ", scep::error_text(be)); exit(1); }
    return msg, a;
}

// What scep::enroll does with a CertRep: check it, open it, read the certificates.
fn read_cert_rep(c: scep::Client&, body: const u8[:], sent: const scep::Attrs&, k: const x509::PrivateKey&,
                 signer: const u8[:]) -> u8[>..], i64 {
    var none: u8[>..] = [];
    let m, e = scep::read_message(body, c.ca_certs, c.legacy);
    if e != scep::OK { return none, e; }
    let ce = scep::check_reply(c, m, sent);       // signed by the CA, our transactionID and nonce
    if ce != scep::OK { return none, ce; }
    let inner, oe = scep::open_envelope(m, k, signer, c.legacy);
    if oe != scep::OK { return none, oe; }
    let certs, crls, ie = scep::read_certs_only(inner);
    return certs, ie;
}

fn main() {
    var s = scep::Server { .. };
    s.ca_key = x509::generate_key(x509::KEY_RSA, 2048);
    var t, ok = x509::template("CN=Example SCEP CA,O=Example", NOW - 3600, NOW + 365 * 86400);
    t.basic_constraints = true;
    t.is_ca = true;
    t.key_usage = x509::KU_KEY_CERT_SIGN | x509::KU_CRL_SIGN | x509::KU_DIGITAL_SIGNATURE | x509::KU_KEY_ENCIPHERMENT;
    let ca, ce = x509::create_certificate(t, x509::marshal_public_key(s.ca_key), "", s.ca_key);
    guard ok && ce == x509::OK else { print(x509::error_text(ce)); exit(1); }
    s.ca_cert = copy(ca);
    s.challenge.append("one-time password");

    // GetCACert, then the device's key, CSR and self-signed signer.
    var c = scep::Client { .. };
    let cas, cae = scep::ca_certs_of(scep::serve(s, "GET", "/scep?operation=GetCACert", "", NOW).body, false);
    guard cae == scep::OK else { print("GetCACert: ", scep::error_text(cae)); exit(1); }
    c.ca_certs = copy(cas);
    let k = x509::generate_key(x509::KEY_RSA, 2048);
    let subject, sok = x509::name_der("CN=device-0042,O=Example");
    let csr, e = scep::make_csr(subject, "", k, "one-time password");
    let signer, se = scep::self_signed(csr, k);
    guard sok && e == scep::OK && se == scep::OK else { print("CSR: ", scep::error_text(e)); exit(1); }

    let msg, sent = pkcs_req(csr, k, signer, c.ca_certs);
    print("PKCSReq: transactionID of ", sent.transaction_id.len, " hex digits, the SHA-256 of our public key");
    let certs, re = read_cert_rep(c, scep::serve(s, "POST", PKI, msg, NOW).body, sent, k, signer);
    print("CertRep: ", scep::error_text(re));
    let r, pe = x509::parse_csr(csr);
    let chain, found = scep::issued_first(certs, r.der[r.spki.start..r.spki.end]);
    let cert = scep::first_cert(chain);
    let pc, pce = x509::parse(cert);
    print("  a certificate for our key: ", found, ", ", x509::subject_text(pc), ", issued by ", x509::issuer_text(pc));
    // verify_chain checks a TLS server certificate; this one is for any use.
    var opts = x509::options();
    opts.key_usages = x509::EKU_ANY;
    print("  chains to the CA: ", x509::error_text(x509::verify_chain_with(cert, "", ca, "", NOW + 60, "", opts)));

    // The wrong challenge password: a signed CertRep saying FAILURE.
    let bad, be = scep::make_csr(subject, "", k, "a guess");
    let msg2, sent2 = pkcs_req(bad, k, signer, c.ca_certs);
    let none, re2 = read_cert_rep(c, scep::serve(s, "POST", PKI, msg2, NOW).body, sent2, k, signer);
    print("wrong password: ", scep::error_text(re2), ", ", scep::fail_name(c.fail_info));
}
