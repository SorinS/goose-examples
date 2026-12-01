// Time-stamping (RFC 3161): a local TSA signs a document's hash with the
// time; the token is checked, and refused for a different document.
//
// A signature says who; a time-stamp says when: that the document existed
// at that moment, which keeps a signature valid after its certificate
// expires and proves a filing came before a deadline. The client sends
// only the document's hash (the TSA never sees the document) and a random
// nonce; the TSA answers with a token, a CMS SignedData over a TSTInfo:
// the hash, the time (genTime), a serial number and its policy. The TSA's
// certificate must carry the extended key usage id-kp-timeStamping alone,
// marked critical (§2.3).
//
// The TSA's clock is passed in, here a fixed time, as are its serial
// numbers, so genTime and the serial are printed; the keys and the nonce
// are random, so only the checks on them are.
//
//   goose run 08-gslib-tour/50_timestamp.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.tsp;
import crypto.x509;
import crypto.x509.keys;
import crypto.x509.create;
import crypto.x509.pool;
import crypto.asn1;
import gslib.encoding.hex;

let NOW:  i64 = 1800000000;  // 2027-01-15 08:00 UTC
let YEAR: i64 = 365 * 86400;

fn main() {
    // The TSA's own CA, and its certificate with the critical EKU.
    let root_key = x509::generate_key(x509::KEY_ED25519);
    var rt, okr = x509::template("CN=Example Time-Stamping Root,O=Example", NOW - YEAR, NOW + 10 * YEAR);
    rt.is_ca = true;
    rt.key_usage = x509::KU_KEY_CERT_SIGN;
    let root, er = x509::create_certificate(rt, x509::marshal_public_key(root_key), "", root_key);
    let tsa_key = x509::generate_key(x509::KEY_ED25519);
    var tt, okt = x509::template("CN=Example TSA,O=Example", NOW - YEAR, NOW + YEAR);
    tt.key_usage = x509::KU_DIGITAL_SIGNATURE;
    var usage: u8[>..] = [];
    asn1::put_oid(usage, tsp::OID_KP_TIME_STAMPING);
    var eku: u8[>..] = [];
    asn1::put(eku, asn1::SEQUENCE, usage);
    x509::put_ext(tt.extra, "2.5.29.37", true, eku);           // extKeyUsage, critical
    let tsa_cert, et = x509::create_certificate(tt, x509::marshal_public_key(tsa_key), root, root_key);
    guard okr && okt && er == x509::OK && et == x509::OK else { print("certificates failed"); exit(1); }

    // The TSA: a policy, an accuracy of one second, serials counted from 1001.
    var t = tsp::Tsa { .. };
    let ei = tsp::tsa_init(t, tsa_cert, tsa_key, "", "1.3.6.1.4.1.99999.1");
    guard ei == tsp::OK else { print("tsa_init: ", tsp::error_text(ei)); exit(1); }
    t.acc_seconds = 1;
    t.precision = 3;
    t.next_serial = 1001;

    // The client: the document's SHA-256 and a nonce, asking for the
    // TSA's certificate in the token (certReq).
    let doc = "Patent claim 1: a self-feeding goose.\n";
    let req, e = tsp::new_request(tsp::SHA256, doc);
    let query, qe = tsp::request_der(req);
    print("request: ", query.len, " bytes, imprint ", hex::to_str(req.imprint));

    // The TSA answers, its clock at NOW and a quarter of a second.
    let reply, status = tsp::respond(t, query, NOW * 1000000000 + 250000000);
    print("reply: ", tsp::status_name(status));

    // The client checks: granted, nonce, imprint, signature, the TSA's
    // certificate and its path to the root at genTime, and genTime near
    // its own clock.
    let r, pe = tsp::parse_response(reply);
    var roots = x509::new_pool();
    x509::pool_add(roots, root);
    let o = tsp::VerifyOptions { now: NOW + 2, .. };
    let info, ve, why = tsp::verify_reply(r, req, roots, "", o);
    guard pe == tsp::OK && ve == tsp::OK else { print("not verified: ", tsp::error_text(ve), " ", x509::error_text(why)); exit(1); }
    print("verified: policy ", info.policy, ", serial ", hex::to_str(info.serial), ", genTime ", info.gen_time, ".",
          info.gen_frac, " +/- ", info.acc_seconds, " s");
    print("  imprint is the document's: ", info.imprint[..] == tsp::digest(tsp::SHA256, doc)[..], ", nonce echoed: ",
          info.nonce[..] == req.nonce[..]);

    // The token, kept with the document, is checked again later: for
    // another document its imprint does not match.
    let o2 = tsp::VerifyOptions { .. };
    let i1, e1, w1 = tsp::verify_token(r.token, tsp::SHA256, tsp::digest(tsp::SHA256, doc), roots, "", o2);
    let i2, e2, w2 = tsp::verify_token(r.token, tsp::SHA256, tsp::digest(tsp::SHA256, "Patent claim 1: a goose.\n"), roots, "", o2);
    print("token, same document: ", tsp::error_text(e1), "; another document: ", tsp::error_text(e2));
    // A client whose clock is an hour off refuses it as a fresh reply.
    let o3 = tsp::VerifyOptions { now: NOW + 3600, .. };
    let i3, e3, w3 = tsp::verify_reply(r, req, roots, "", o3);
    print("checked an hour later as a fresh reply: ", tsp::error_text(e3));
}
