// CMS SignedData: a document signed with a certificate, attached and
// detached, verified, its signer checked against a CA; changes refused.
//
// CMS (RFC 5652, once PKCS #7) is the signed envelope under S/MIME mail,
// code signing, time-stamps and SCEP. A SignedData carries the content
// (or leaves it out: detached, as for a file with a .p7s beside it), the
// signer's certificate, and a signature over signed attributes that hold
// the content's digest. `cms_verify` checks that signature against the
// certificate the message itself carries, which proves nothing about who
// that is: the caller must still check the certificate's path to a CA it
// trusts, as here with `verify_chain_with`.
//
// Ed25519 (RFC 8419) and ML-DSA-65 (RFC 9882, post-quantum) sign here;
// the keys are random, so only results are printed.
//
//   goose run 08-gslib-tour/47_cms_signed.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.x509;
import crypto.bignum;
import crypto.x509.keys;
import crypto.x509.create;
import crypto.x509.verify;
import crypto.x509.cms;

let NOW: i64 = 1800000000;   // 2027-01-15 08:00 UTC

fn fail(what: const u8[:], e: i64) { print(what, ": ", x509::error_text(e)); exit(1); }

fn cert_for(subject: const u8[:], k: const x509::PrivateKey&, ca: const u8[:], ca_key: const x509::PrivateKey&) -> u8[>..] {
    var t, ok = x509::template(subject, NOW - 86400, NOW + 365 * 86400);
    t.is_ca = ca.len == 0;
    t.key_usage = if ca.len == 0 { x509::KU_KEY_CERT_SIGN } else { x509::KU_DIGITAL_SIGNATURE };
    if ca.len > 0 { t.ext_key_usage = x509::EKU_EMAIL_PROTECTION; }
    let der, e = x509::create_certificate(t, x509::marshal_public_key(k), ca, ca_key);
    guard ok && e == x509::OK else { fail(subject, e); }
    return der;
}

// The receiver's side: the signature, then the signer's path to our CA.
fn check(what: const u8[:], sd: const x509::SignedData&, signer: const x509::Cert&, ev: i64, ca: const u8[:]) {
    if ev != x509::OK { print(what, ": ", x509::error_text(ev)); return; }
    var opts = x509::options();
    opts.key_usages = x509::EKU_EMAIL_PROTECTION;
    let e = x509::verify_chain_with(signer.der, x509::cms_certs(sd), ca, "", NOW, "", opts);
    if e == x509::OK { print(what, ": ok, signed by ", x509::subject_text(signer)); }
    else { print(what, ": signature ok, but the signer's certificate: ", x509::error_text(e)); }
}

fn main() {
    let ca_key = x509::generate_key(x509::KEY_ED25519);
    let ca = cert_for("CN=Example Mail CA,O=Example", ca_key, "", ca_key);
    let key = x509::generate_key(x509::KEY_ED25519);
    let sc, e0 = x509::parse(cert_for("CN=alice@example.com", key, ca, ca_key));
    let doc = "Meeting moved to Thursday, 10:00.\n";

    // Attached, with a signingTime attribute (fixed, so it is printed).
    let o = x509::CmsSignOptions { signing_time: NOW, .. };
    let att, ok1 = x509::cms_sign_with(x509::OID_CMS_DATA, doc, key, sc, "", x509::SIG_ED25519, 0, o);
    guard ok1 else { print("signing failed"); exit(1); }
    let sd, ep = x509::cms_parse_signed(att);
    guard ep == x509::OK else { fail("parse", ep); }
    let who, ev = x509::cms_verify(sd);
    check("attached", sd, who, ev, ca);
    let when, okt = x509::cms_signing_time(sd);
    print("  content \"", x509::cms_content(sd)[..doc.len - 1], "\", signed at ", when);

    // Detached: the content is not in the message; the verifier has it.
    let od = x509::CmsSignOptions { detached: true, .. };
    let det, ok2 = x509::cms_sign_with(x509::OID_CMS_DATA, doc, key, sc, "", x509::SIG_ED25519, 0, od);
    let sd2, ep2 = x509::cms_parse_signed(det);
    guard ok2 && ep2 == x509::OK else { fail("detached", ep2); }
    let w2, ev2 = x509::cms_verify_detached(sd2, doc);
    check("detached", sd2, w2, ev2, ca);
    let w3, ev3 = x509::cms_verify_detached(sd2, "Meeting moved to Friday, 10:00.\n");
    check("detached, other text", sd2, w3, ev3, ca);

    // A byte of the attached content changed.
    var bad = copy(att);
    for i in bad.len - 8 { if bad[i..i + 8] == "Thursday" { bad[i] = 't'; } }
    let sd4, ep4 = x509::cms_parse_signed(bad);
    let w4, ev4 = x509::cms_verify(sd4);
    check("content changed", sd4, w4, ev4, ca);

    // A good signature from a certificate our trusted CA did not issue.
    let other_key = x509::generate_key(x509::KEY_ED25519);
    check("trusting another CA", sd, who, ev, cert_for("CN=Other CA", other_key, "", other_key));

    // Post-quantum: ML-DSA-65 signs the same way (digest SHA-512).
    let pq_key = x509::generate_key(x509::KEY_MLDSA65);
    let pc, e6 = x509::parse(cert_for("CN=bob@example.com", pq_key, ca, ca_key));
    let pqs, ok6 = x509::cms_sign_with(x509::OID_CMS_DATA, doc, pq_key, pc, "", x509::SIG_MLDSA, 0, o);
    let sd6, ep6 = x509::cms_parse_signed(pqs);
    guard ok6 && ep6 == x509::OK else { fail("ML-DSA", ep6); }
    let w6, ev6 = x509::cms_verify(sd6);
    check("ML-DSA-65", sd6, w6, ev6, ca);
}
