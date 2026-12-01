// Net addresses: IP addresses parsed, printed, classified and matched.
//
// `net::Addr` keeps an address as 16 bytes (IPv4 as ::ffff:a.b.c.d inside),
// its kind and an IPv6 zone, the way Go's netip does. One IPv6 address has
// many spellings, so RFC 5952 fixes one for printing: lower case, no
// leading zeros, and the longest run of zero groups (the first, if two
// tie) written as `::`. Compare addresses as values, never as text. The
// classes (loopback, private, link-local, global) decide what a server
// trusts, and prefixes are allow lists. Host names outside ASCII go to
// DNS as Punycode (RFC 3492), each such label as `xn--...`. Nothing here
// touches the network; `net::dial` and `net::listen` are the sockets.
//
//   goose run 08-gslib-tour/68_net_addresses.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.6";
import gslib.net.ip;
import gslib.net.idna;

fn main() {
    // Spellings in, RFC 5952 out (cases from gslib's tests).
    for text in ["2001:DB8::1", "2001:db8:0:0:1:0:0:1", "2001:db8:0:0:0:1:0:0", "0001:0db8::0010", "0:0:0:0:0:0:0:0",
                 "300.1.1.1", "1.2.3.04"] {
        let a, ok = net::parse_addr(text);
        if ok { print(text, " -> ", a); } else { print(text, " -> not an address"); }
    }

    print("\nclasses:");
    for text in ["127.0.0.1", "::1", "10.1.2.3", "fd00::7", "169.254.0.9", "fe80::1%eth0", "8.8.8.8", "2001:4860::8888",
                 "::ffff:10.0.0.1"] {
        let a, ok = net::parse_addr(text);
        var kind = "global";
        if net::is_loopback(a) { kind = "loopback"; }
        else if net::is_private(a) { kind = "private"; }
        else if net::is_link_local_unicast(a) { kind = "link-local"; }
        else if !net::is_global_unicast(a) { kind = "other"; }
        print("  ", text, ": IPv", if net::is_4(a) { 4 } else { 6 }, ", ", kind);
    }

    // An allow list of networks. A prefix written with host bits set is
    // still valid; prefix_masked shows the network it means.
    var allow: net::Prefix[>..] = [];
    for p in ["10.0.0.0/8", "192.168.0.0/16", "2001:db8:abcd::1/36"] {
        let pre, ok = net::parse_prefix(p);
        guard ok else { print("bad prefix ", p); exit(1); }
        allow.push(pre);
    }
    let masked = net::prefix_masked(allow[2]);      // a const& takes a variable, not a call's result
    print("\nallow list: two IPv4 networks and ", net::prefix_string(masked));
    for text in ["10.20.30.40", "192.169.0.1", "2001:db8:a123::5", "2001:db8:b000::5", "::ffff:10.0.0.1"] {
        let a, ok = net::parse_addr(text);
        var allowed = false;
        for pre in allow { if net::prefix_contains(pre, a) { allowed = true; } }
        print("  ", text, if allowed { " allowed" } else { " refused" });
    }
    // (the last is IPv6: an IPv4 prefix never holds a mapped address; net::unmap first)

    // host:port, with brackets around an IPv6 host.
    let ap, okap = net::parse_addr_port("[2001:db8::1]:8443");
    print("\n[2001:db8::1]:8443 -> address ", ap.addr, ", port ", ap.port);
    let host, port, oks = net::split_host_port("example.com:443");
    print("split example.com:443 -> ", host, " and ", port);
    print("join 2001:db8::1 and 443 -> ", net::join_host_port("2001:db8::1", "443"));

    // Punycode for names outside ASCII; ASCII names pass through.
    for name in ["Bücher.example", "www.münchen.de", "plain.Example"] {
        let a, ok = net::to_ascii_host(name);
        print(name, " -> ", a);
    }
}
