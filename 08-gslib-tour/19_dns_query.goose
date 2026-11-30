// A DNS query: ask the system's resolver for example.com's addresses.
//
// gslib's dns module builds and parses messages (`dns::Msg`) and has a
// client that sends them over UDP, retrying over TCP when a reply comes
// back truncated. The resolver to ask comes from /etc/resolv.conf, as the
// C library's would. Every call returns `dns::OK` or an error code.
//
// Needs the network (and a POSIX resolv.conf), so the tests only
// type-check and build it:
//
//   goose run 08-gslib-tour/19_dns_query.goose
//
// test: network
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import gslib.dns;
import gslib.dns.msg;
import gslib.dns.edns;
import gslib.dns.zone;
import gslib.dns.client;

fn main() {
    let cfg, ok = dns::client_config_file("/etc/resolv.conf");
    guard ok && cfg.servers.len > 0 else { abort("no nameserver in /etc/resolv.conf"); }
    let server = cfg.servers[0];

    var c = dns::Client { .. };
    c.tcp_fallback = true;
    for qtype in [dns::TYPE_A, dns::TYPE_AAAA] {
        var m = dns::Msg { .. };
        let e = dns::set_question(m, "example.com.", qtype);
        guard e == dns::OK else { abort(dns::error_text(e)); }
        dns::set_edns0(m, 1232, false);

        var r = dns::Msg { .. };
        let xe = dns::exchange(c, m, server, r);
        guard xe == dns::OK else { abort(str(dns::error_text(xe), " asking ", server)); }
        dns::each_rr(r.answer) { rr => print(dns::rr_string(r.answer, rr)); };
    }
}
