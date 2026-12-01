// SAML: an identity provider and a service provider in one program.
//
// In a SAML login the user's browser carries the messages: the service
// provider (SP, the application) sends an AuthnRequest to the identity
// provider (IdP), which answers with a Response whose Assertion, signed
// with the IdP's key (XML-DSig), says who the user is and lists their
// attributes. Each side knows the other from its metadata: entity ID,
// endpoints, certificate. The SP checks the signature, the audience, the
// times and that the Response answers its own request, and then reads
// only what the signature covers. That last rule is what stops XML
// signature wrapping, where an attacker moves the signed assertion inside
// one of their own. Keys and message IDs are random, so only results are
// printed; both sides' clocks are set to a fixed `now`.
//
//   goose run 08-gslib-tour/64_saml.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.6";
import gslib.saml;
import gslib.saml.metadata;
import gslib.saml.sp;
import gslib.saml.idp;
import crypto.x509;
import crypto.x509.keys;
import crypto.x509.create;

let NOW: i64 = 1780000000;     // 2026-05-28, inside the certificates' year

fn key_and_cert(name: const u8[:]) -> x509::PrivateKey, u8[>..] {
    let key = x509::generate_key(x509::KEY_EC_P256);
    var t, ok = x509::template(str("CN=", name), 1767225600, 1798761600);
    let der, e = x509::create_certificate(t, x509::marshal_public_key(key), "", key);
    guard ok && e == x509::OK else { print("no certificate"); exit(1); }
    return key, der;
}

fn main() {
    var sp = saml::Sp { now: NOW, .. };
    sp.entity_id.append("https://sp.example.test/metadata");
    sp.acs_url.append("https://sp.example.test/acs");
    let sk, sc = key_and_cert("sp.example.test");
    saml::sp_set_key(sp, sk, sc);
    sp.want_assertions_signed = true;
    var idp = saml::Idp { now: NOW, .. };
    idp.entity_id.append("https://idp.example.test/metadata");
    idp.sso_url.append("https://idp.example.test/sso");
    let ik, ic = key_and_cert("idp.example.test");
    saml::idp_set_key(idp, ik, ic);

    // Each reads the other's metadata, as it would come in a file.
    var md: u8[>..] = [];
    var sp_meta = saml::Entity { .. };
    var idp_meta = saml::Entity { .. };
    saml::sp_metadata(sp, false, md);
    guard saml::parse_metadata(sp_meta, md, "") == saml::OK else { print("SP metadata: ", sp_meta.message); exit(1); }
    md.clear();
    saml::idp_metadata(idp, false, md);
    guard saml::parse_metadata(idp_meta, md, "") == saml::OK else { print("IdP metadata: ", idp_meta.message); exit(1); }

    // SP -> IdP: an AuthnRequest in a redirect URL. The SP keeps its ID.
    var req = saml::Outgoing { .. };
    guard saml::authn_request(sp, idp_meta, saml::BINDING_REDIRECT, "/inbox", req) == saml::OK else { exit(1); }
    let request_id = copy(req.id);
    var m = saml::Received { .. };
    saml::read_redirect(m, req.url[find(req.url, "?") + 1..], saml::DEFAULT_MAX_MESSAGE);
    var ar = saml::Message { .. };
    guard saml::idp_read_authn_request(idp, sp_meta, m, ar) == saml::OK else { print("IdP: ", ar.message); exit(1); }
    print("IdP got an AuthnRequest from ", ar.issuer, ", to answer at ", ar.acs_url);

    // IdP -> SP: the signed Response for alice, with her attributes.
    var user = saml::Login { .. };
    user.name_id.append("alice@example.test");
    user.name_id_format.append(saml::NAMEID_EMAIL);
    saml::add_value(user, "mail", "alice@example.test");
    saml::add_value(user, "groups", "staff");
    var resp = saml::Outgoing { .. };
    guard saml::idp_response(idp, sp_meta, ar, user, resp) == saml::OK else { exit(1); }
    var got = saml::Received { .. };
    saml::read_xml(got, false, resp.xml, sp.max_message);
    var a = saml::Assertion { .. };
    let e = saml::process_response(sp, idp_meta, got, request_id, a);
    print("SP: ", saml::error_text(e), ", NameID ", a.name_id, ", assertion signed ", a.assertion_signed);
    saml::each_attribute(a) { name, info => saml::each_value(a, name) { v => print("  ", name, " = ", v); }; };
    print("  remember assertion until ", saml::time_text(a.replay_until));

    // One changed attribute value breaks the signature.
    let at = find(resp.xml, ">staff<") + 1;
    let changed = str(resp.xml[..at], "admins", resp.xml[at + 5..]);
    var c = saml::Received { .. };
    saml::read_xml(c, false, changed, sp.max_message);
    let ce = saml::process_response(sp, idp_meta, c, request_id, a);
    print("staff changed to admins: ", saml::error_text(ce), " (", a.message, ")");

    // Wrapping: the signed assertion moved inside a forged one.
    let s = find(resp.xml, "<saml:Assertion ");
    let end = find(resp.xml, "</saml:Assertion>") + 17;
    let wrapped = str(resp.xml[..s], "<saml:Assertion ID=\"_evil\" Version=\"2.0\" IssueInstant=\"", saml::time_text(NOW),
                      "\"><saml:Issuer>https://idp.example.test/metadata</saml:Issuer>", resp.xml[s..end], "</saml:Assertion>",
                      resp.xml[end..]);
    var w = saml::Received { .. };
    saml::read_xml(w, false, wrapped, sp.max_message);
    let we = saml::process_response(sp, idp_meta, w, request_id, a);
    print("signed assertion wrapped in a forged one: ", saml::error_text(we), " (", a.message, ")");

    // The genuine Response, an hour later.
    sp.now = NOW + 3600;
    print("an hour later: ", saml::error_text(saml::process_response(sp, idp_meta, got, request_id, a)), " (", a.message, ")");
}
