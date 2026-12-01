// XML canonicalization and XML Signature: one canonical byte form, an
// enveloped signature over it, changes and signature wrapping refused.
//
// The same XML can be written many ways: attributes in any order, ' or ",
// <e/> or <e></e>, namespaces declared here or higher up. A signature
// needs one form, so XML Signature signs the canonical one (C14N): sorted
// attributes, expanded empty elements, only the namespaces needed. An
// enveloped signature sits inside the element it signs, as SAML puts one
// in each assertion. The classic attack on that (signature wrapping)
// leaves the signed element in place and adds an evil one beside it, so
// the program must read only what verification says was signed: here the
// nodes in `Verified.refs`, never a fresh lookup by name.
//
// Ed25519 signs; its key is random, so the signed document is not printed.
//
//   goose run 08-gslib-tour/49_xml_signature.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.6";
import gslib.encoding.xml;
import gslib.encoding.xml.c14n;
import gslib.encoding.xml.dsig;
import crypto.x509;
import crypto.x509.keys;
import crypto.x509.create;

let SHOP = "urn:example:shop";

fn c14n(text: const u8[:]) -> u8[>..] {
    var d = xml::Doc { .. };
    let e = xml::parse(d, text);
    guard e.code == xml::OK else { print(e.message); exit(1); }
    var out: u8[>..] = [];
    let m = xml::C14n { method: xml::EXC_C14N, .. };   // exclusive, as signatures use
    xml::canonicalize(d, 0, m, out);
    return out;
}

fn main() {
    // Two spellings of one document, one canonical form.
    let a = c14n("<order xmlns:x='urn:unused' total='42.00' id=\"o1\"><item qty='2'/></order>");
    let b = c14n("<order id='o1'   total=\"42.00\"><item qty=\"2\"></item></order>");
    print(a);
    print("both spellings canonicalize the same: ", a == b);

    // The order, signed by the shop: the Signature appended inside it.
    let key = x509::generate_key(x509::KEY_ED25519);
    var t, okt = x509::template("CN=shop.example.com", 1800000000, 1831536000);
    let cert_der, ce = x509::create_certificate(t, x509::marshal_public_key(key), "", key);
    let cert, pe = x509::parse(cert_der);
    var d = xml::Doc { .. };
    let e = xml::parse(d, "<Orders xmlns=\"urn:example:shop\"><Order ID=\"o1\"><Total>42.00</Total></Order></Orders>");
    let sig, se = xml::sign_enveloped(d, xml::first_element(d, xml::root_element(d)), -1, key, cert_der);
    guard okt && ce == x509::OK && e.code == xml::OK && se == xml::OK else { print("signing failed"); exit(1); }
    var wire: u8[>..] = [];
    xml::write_document(d, wire);

    // The receiver parses and verifies with the certificate it trusts,
    // then reads the Total from the node verification returns.
    var r = xml::Doc { .. };
    xml::parse(r, wire);
    let v = xml::verify_enveloped(r, xml::first_element(r, xml::root_element(r)), cert);
    var total: u8[>..] = [];
    xml::text_content(r, xml::child(r, v.refs[0], SHOP, "Total"), total);
    print("received: ", xml::dsig_error_name(v.code), ", Total ", total);

    // A changed Total: the digest of the signed element no longer matches.
    var m = xml::Doc { .. };
    xml::parse(m, wire);
    let mo = xml::first_element(m, xml::root_element(m));
    xml::set_text(m, xml::child(m, mo, SHOP, "Total"), "4.20");
    print("Total changed: ", xml::dsig_error_name(xml::verify_enveloped(m, mo, cert).code));

    // Wrapping: an evil order is added and the signature moved into it;
    // o1 stays, unchanged, so the signature itself still checks.
    var w = xml::Doc { .. };
    xml::parse(w, wire);
    let real = xml::first_element(w, xml::root_element(w));
    let evil = xml::element(w, xml::root_element(w), "", "Order", SHOP);
    xml::set_attr(w, evil, "ID", "evil");
    xml::text(w, xml::element(w, evil, "", "Total", SHOP), "0.01");
    xml::move_to(w, xml::child(w, real, xml::DSIG_NS, "Signature"), evil, -1);
    print("wrapped, the evil order as signed: ", xml::dsig_error_name(xml::verify_enveloped(w, evil, cert).code));
    let vo = xml::VerifyOptions { .. };
    let vs = xml::verify(w, xml::child(w, evil, xml::DSIG_NS, "Signature"), cert, vo);
    let id, has = xml::id_of(w, vs.refs[0]);
    print("the bare signature: ", xml::dsig_error_name(vs.code), ", over ", id, "; the evil Total signed: ",
          xml::is_signed(w, vs, xml::child(w, evil, SHOP, "Total")));
}
