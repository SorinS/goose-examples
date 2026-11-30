// ASN.1 DER: write a small record, read it back field by field, refuse what DER forbids.
//
// Certificates, keys, CMS and Kerberos are all ASN.1 written in DER: each
// value is a tag, a length and the content, and a SEQUENCE's content is
// just more of them. DER allows exactly one encoding of every value, which
// is what lets a signature cover the bytes. goose-crypto's asn1 writes into a
// `u8[>..]` (build a SEQUENCE's content in its own buffer, then wrap it)
// and reads without copying: `parse` gives a `Tlv` of offsets into your
// buffer, `children_of` the fields, and the typed readers decode one when
// asked. Each reader returns its value and a bool, false for anything that
// is not strict DER: a trailing byte, a cut-off end, a padded length.
//
//   goose run 08-gslib-tour/40_asn1_der.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.asn1;
import gslib.encoding.hex;

fn main() {
    // Record ::= SEQUENCE { version INTEGER, name UTF8String, kind OBJECT
    //   IDENTIFIER, active BOOLEAN, payload OCTET STRING, issued Time }
    var body: u8[>..] = [];
    asn1::put_i64(body, 2);
    asn1::put_utf8_string(body, "Zoë");
    asn1::put_oid(body, "1.3.6.1.4.1.99999.1");
    asn1::put_bool(body, true);
    asn1::put_octets(body, [0xde, 0xad, 0xbe, 0xef]);
    asn1::put_time(body, 1700000000);              // UTCTime 231114221320Z
    var der: u8[>..] = [];
    asn1::put(der, asn1::SEQUENCE, body);
    print(der.len, " bytes: ", hex::to_str(der));

    // The layout as `openssl asn1parse` shows it: offset, depth, header
    // length, content length, and class:number (0:16 is SEQUENCE).
    let d, okd = asn1::dump(der);
    guard okd else { print("dump failed"); exit(1); }
    print(d[..d.len - 1]);

    // Read it back: the one element filling der, then its six fields.
    let top, ok = asn1::parse(der);
    let f, okf = asn1::children_of(der, top, asn1::SEQUENCE);
    guard ok && okf && f.len == 6 else { print("not a Record"); exit(1); }
    let version, ok0 = asn1::read_i64(der, f[0]);
    let name, ok1 = asn1::read_string(der, f[1]);
    let kind, ok2 = asn1::read_oid(der, f[2]);
    let active, ok3 = asn1::read_bool(der, f[3]);
    let payload, ok4 = asn1::read_octets(der, f[4]);
    let issued, ok5 = asn1::read_time(der, f[5]);
    guard ok0 && ok1 && ok2 && ok3 && ok4 && ok5 else { print("a field did not decode"); exit(1); }
    print("version ", version, ", name ", name, ", kind ", kind, ", active ", active);
    print("payload ", hex::to_str(payload), ", issued ", issued);

    // Reading a field with the wrong reader fails too: the name is not an
    // INTEGER.
    let n, okn = asn1::read_i64(der, f[1]);
    print("name read as INTEGER: ", okn);

    // DER is strict about framing.
    var trailing = copy(der);
    trailing.push(0);
    let t1, ok6 = asn1::parse(trailing);
    let t2, ok7 = asn1::parse(der[..der.len - 1]);
    let padded: u8[] = [0x30, 0x81, 0x03, 0x02, 0x01, 0x07];   // 81 03: a long form for 3
    let t3, ok8 = asn1::parse(padded);
    print("trailing byte accepted: ", ok6);
    print("truncated accepted:     ", ok7);
    print("padded length accepted: ", ok8);

    // BER, as LDAP servers send it, allows that padded length; the readers
    // take it when asked with ber = true.
    let t4, ok9 = asn1::parse(padded, true);
    let kids, ok10 = asn1::children_of(padded, t4, asn1::SEQUENCE, true);
    guard ok9 && ok10 && kids.len == 1 else { print("BER refused"); exit(1); }
    let v, ok11 = asn1::read_i64(padded, kids[0]);
    print("padded length as BER:   ", ok11, ", holding ", v);
}
