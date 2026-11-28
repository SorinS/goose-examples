// Reading an X.509 certificate: PEM to DER to a parsed `Cert`.
//
// data/test-chain.pem is a two-certificate chain made for these examples
// (a test root and a leaf for www.example.com; no private keys are kept).
// `embed_file` puts its bytes into the program when it is compiled, so the
// example needs no file at run time. `asn1::pem_decode` gives the DER of
// each block, `x509::parse` returns a `Cert` and an error code, and the
// `x509::` helpers read names, dates, keys, usages and SANs from it.
// Errors are i64 codes with `x509::OK` for success, as across gslib, and
// `x509::error_text` names them.
//
//   goose run 08-gslib-tour/09_parse_certificate.goose
import std;
import gslib from "SorinS/gslib@9d0d5a486819dee9a37344e5eabf9ba6f1109973";
import gslib.crypto.x509;
import gslib.encoding.asn1;
import gslib.crypto.bignum;

fn date(t: i64) -> u8[>..] {
    let y, m, d = asn1::civil_from_days(t / 86400);
    var out: u8[>..] = [];
    format_int(out, y, 10, 4, '0');
    out.push('-');
    format_int(out, m, 10, 2, '0');
    out.push('-');
    format_int(out, d, 10, 2, '0');
    return out;
}

fn key_name(k: i64) -> const u8[:] {
    match k {
        x509::KEY_RSA => "RSA",
        x509::KEY_EC_P256 => "ECDSA P-256",
        x509::KEY_EC_P384 => "ECDSA P-384",
        x509::KEY_ED25519 => "Ed25519",
        _ => "other",
    }
}

fn main() {
    let ders, ok = asn1::pem_decode(embed_file("data/test-chain.pem"), "CERTIFICATE");
    guard ok && ders.len == 2 else { abort("expected two certificates"); }

    for der in ders {
        let c, e = x509::parse(der);
        guard e == x509::OK else { abort(str("parse: ", x509::error_text(e))); }
        print("subject  ", x509::subject_text(c));
        print("issuer   ", x509::issuer_text(c));
        print("serial   ", x509::serial_hex(c));
        print("valid    ", date(c.not_before), " to ", date(c.not_after));
        print("key      ", key_name(c.key_type), ", CA ", c.is_ca);
        for n in x509::dns_names(c) { print("DNS name ", n); }
        if c.ext_key_usage & x509::EKU_SERVER_AUTH != 0 { print("usage    TLS server authentication"); }
        var fp: u8[>..] = [];
        for b in bignum::hash_bits(256, c.der) { format_uint(fp, b, 16, 2, '0'); }
        print("sha256   ", fp);
        if x509::self_issued(c) { print("self-signed, signature ", x509::error_text(x509::check_signature(c, c))); }
        if !c.is_ca {
            print("matches www.example.com ", x509::matches_host(c, "www.example.com"),
                  ", mail.example.com ", x509::matches_host(c, "mail.example.com"));
        }
        print("");
    }
}
