// DNS offline: messages packed and unpacked, a zone file, DNSSEC signing.
//
// A DNS message is a header and four sections (question, answer,
// authority, additional) of resource records, packed into a few hundred
// bytes with names compressed. gslib's dns is a port of Go's miekg/dns:
// records are written and printed in the same zone-file text, and a whole
// message prints as dig shows it. The ID is normally random; it is fixed
// here so the output stays the same. A small zone is parsed from text
// ($ORIGIN, $TTL, owners left out). DNSSEC then signs an RRset: an RRSIG
// over the records, made with the zone's key, that a resolver checks with
// the DNSKEY, which the parent zone vouches for with a DS digest. RFC 8080
// gives an Ed25519 key and the signature it must make; Ed25519 is
// deterministic, so the RRSIG comes out exactly as printed in the RFC.
//
//   goose run 08-gslib-tour/57_dns_offline.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.dns;
import gslib.dns.msg;
import gslib.dns.edns;
import gslib.dns.zone;
import gslib.dns.dnssec;

fn check(what: const u8[:], e: i64) {
    guard e == dns::OK else { print(what, ": ", dns::error_text(e)); exit(1); }
}

let ZONE = """
    $ORIGIN example.org.
    $TTL 3600
    @     IN SOA ns1 hostmaster 2026112901 7200 3600 1209600 300
          IN NS  ns1
          IN MX  10 mail
    ns1   IN A   192.0.2.1
    mail  IN A   192.0.2.25
    www   300 IN CNAME @
    """;

fn main() {
    // The client's query, packed; the server unpacks it and answers.
    var q = dns::Msg { .. };
    check("question", dns::set_question(q, "example.org.", dns::TYPE_MX));
    q.hdr.id = 0x1234;
    dns::set_edns0(q, 1232, false);
    var wire: u8[>..] = [];
    check("pack", dns::pack(q, wire));
    var req = dns::Msg { .. };
    check("unpack", dns::unpack(wire, req));
    var resp = dns::Msg { .. };
    dns::set_reply(resp, req);
    resp.hdr.authoritative = true;
    check("rr", dns::new_rr(resp.answer, "example.org. 3600 IN MX 10 mail.example.org."));
    check("rr", dns::new_rr(resp.extra, "mail.example.org. 3600 IN A 192.0.2.25"));
    var packed: u8[>..] = [];
    check("pack reply", dns::pack(resp, packed));
    var r = dns::Msg { .. };
    check("unpack reply", dns::unpack(packed, r));
    print("query ", wire.len, " bytes, reply ", packed.len, " bytes:");
    print(dns::msg_string(r));

    // A zone from text.
    var opts = dns::ZoneOptions { .. };
    var zone: u8[>..] = [];
    let zr = dns::parse_zone(ZONE, opts, zone);
    guard zr.err == dns::OK else { print("zone line ", zr.line, ": ", zr.msg); exit(1); }
    print("zone: ", dns::rr_count(zone), " records");
    dns::each_rr(zone) { rr => print("  ", dns::rr_string(zone, rr)); };

    // DNSSEC with RFC 8080 §6.1's key: sign the MX RRset, verify it.
    var keyrr: u8[>..] = [];
    check("DNSKEY", dns::new_rr(keyrr, "example.com. 3600 IN DNSKEY 257 3 15 l02Woi0iS8Aa25FQkUd9RMzZHJpBoRQwAQEX1SxZJA4="));
    let kr = dns::rr_at(keyrr, 0);
    let k, ke = dns::read_private_key("Private-key-format: v1.2\nAlgorithm: 15 (ED25519)\nPrivateKey: ODIyNjAzODQ2MjgwODAxMjI2NDUxOTAyMDQxNDIyNjI=\n",
                                      kr.rdata(keyrr));
    check("private key", ke);
    print("\nDNSKEY key tag ", dns::key_tag(kr.rdata(keyrr)));
    var set: u8[>..] = [];
    check("MX", dns::new_rr(set, "example.com. 3600 IN MX 10 mail.example.com."));
    var sig: u8[>..] = [];
    check("sign", dns::sign_rrset(set, k, kr.name(keyrr), kr.rdata(keyrr), 1438207200, 1440021600, sig));
    let srr = dns::rr_at(sig, 0);
    print(dns::rr_string(sig, srr));
    print("  RFC 8080 §6.1: ", find(dns::rr_string(sig, srr), "oL9krJun7xfBOIWcGHi7mag5/hdZrKWw15jPGrHpjQeRAvTdszaPD+QLs3fx8A4M3e23mRZ9VrbpMngwcrqNAg==") > 0);
    print("verify: ", dns::error_text(dns::verify_rrsig(srr.rdata(sig), set, kr.name(keyrr), kr.rdata(keyrr))),
          ", inside its validity period: ", dns::validity_period(srr.rdata(sig), 1439000000));
    var forged: u8[>..] = [];
    check("MX", dns::new_rr(forged, "example.com. 3600 IN MX 10 evil.example.net."));
    print("a changed RRset: ", dns::error_text(dns::verify_rrsig(srr.rdata(sig), forged, kr.name(keyrr), kr.rdata(keyrr))));

    // The DS record the parent zone publishes (SHA-256 of the DNSKEY).
    var ds: u8[>..] = [];
    check("DS", dns::ds_rdata(kr.name(keyrr), kr.rdata(keyrr), dns::DIGEST_SHA256, ds));
    var dsrr: u8[>..] = [];
    dns::rr_append(dsrr, kr.name(keyrr), dns::TYPE_DS, dns::CLASS_INET, 3600, ds);
    let dstext = dns::rr_string(dsrr, dns::rr_at(dsrr, 0));
    print(dstext);
    print("  RFC 8080 §6.1: ", find(dstext, "3613 15 2 3AA5AB37EFCE57F737FC1627013FEE07BDF241BD10F3B1964AB55C78E79A304B") > 0);
}
