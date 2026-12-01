// HTTP without a network: URLs, HTTP/1.1 messages, and HTTP/2's HPACK.
//
// Most of HTTP is text and bytes with rules, and gslib keeps those rules
// apart from the sockets (12_http_server is the part with sockets). A URL
// is parsed into its parts and links on a page resolve against it (RFC
// 3986 §5.2). An HTTP/1.1 request is written field by field, which keeps
// CR and LF out of values, and parsed back the way a server reads it,
// framing included; a request built to smuggle a second one past a proxy
// is refused with the status to answer. HTTP/2 compresses its header
// fields with HPACK: an encoder and a decoder each keep a table of fields
// seen, so a repeated request costs a few bytes; the encoder reproduces RFC
// 7541's Appendix C.4 blocks byte for byte.
//
//   goose run 08-gslib-tour/53_http_messages.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.6";
import gslib.net.http;
import gslib.net.http.url;
import gslib.net.http.h1;
import gslib.net.http.hpack;
import gslib.encoding.hex;

// One RFC 7541 C.4 request through the encoder, then the decoder.
fn hpack_request(enc: http::HpackTable&, dec: http::HpackTable&, extra: bool, want: const u8[:]) {
    var blk: u8[>..] = [];
    http::hpack_begin(enc, blk);
    http::hpack_field(enc, blk, ":method", "GET", false);
    http::hpack_field(enc, blk, ":scheme", "http", false);
    http::hpack_field(enc, blk, ":path", "/", false);
    http::hpack_field(enc, blk, ":authority", "www.example.com", false);
    if extra { http::hpack_field(enc, blk, "cache-control", "no-cache", false); }
    var recs: u8[>..] = [];
    guard http::hpack_decode(dec, blk, 65536, recs) == http::HPACK_OK else { print("the block does not decode"); exit(1); }
    var n = 0;
    http::each_hpack_field(recs) { name, value, sensitive => n++; };
    print("  ", hex::to_str(blk), "  ", n, " fields, table ", dec.size, " bytes, as the RFC: ", hex::to_str(blk) == want);
}

fn main() {
    let u, e = http::url_parse("https://Example.COM:8443/docs/guide/intro.html?lang=en#install");
    guard e == 0 else { print(http::url_error_text(e)); exit(1); }
    print(http::url_scheme(u), " | ", http::url_host(u), " | ", http::url_port(u), " | ", http::url_path(u), " | ",
          http::url_query(u), " | ", http::url_fragment(u));
    for link in ["../api/", "?lang=fr", "//cdn.example.com/x.js"] {
        let r, er = http::url_resolve(u, link);
        print("  ", link, " -> ", http::url_text(r));
    }
    var seg: u8[>..] = [];
    http::path_escape(seg, "annual report/Q1.pdf");
    print("  path segment: ", seg);

    // HTTP/1.1: a request written, then read as a server reads it.
    var f: u8[>..] = [];
    http::add_field(f, "Host", "api.example.com");
    print("a CR LF in a field value taken: ", http::add_field(f, "X-Note", "a\r\nInjected: yes"));
    let body = "{\"count\":3}";
    http::add_content_length(f, body.len);
    var req: u8[>..] = [];
    guard http::write_request_head(req, "POST", "/v1/items", f) else { print("the head was refused"); exit(1); }
    req.append(body);
    let lim = http::default_limits();
    let h, n = http::parse_request(req, lim);
    var head: u8[>..] = [];  // the head as text, without its CRs
    for c in req[..max(n - 4, 0)] { if c != '\r' { head.push(c); } }
    print(head);
    let fr, ef = http::request_framing(req, h);
    guard n > 0 && ef == 0 && fr.kind == http::BODY_LENGTH else { print("the request does not parse: ", n); exit(1); }
    print("parsed: ", req[h.method.pos..h.method.end], " ", req[h.target.pos..h.target.end], ", ", h.fields.len,
          " fields, body \"", req[n..n + fr.length], "\"");
    let smuggle = "POST / HTTP/1.1\r\nHost: a\r\nContent-Length: 4\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\n";
    let sh, sn = http::parse_request(smuggle, lim);
    let sf, se = http::request_framing(smuggle, sh);
    print("Content-Length with Transfer-Encoding: refused with ", -se);

    // HPACK, RFC 7541 C.4.1 and C.4.2 (Huffman-coded, from gslib's
    // net/http/test/vectors/hpack_rfc.txt): the second request reuses the table.
    var enc = http::hpack_table(4096);
    var dec = http::hpack_table(4096);
    print("HPACK:");
    hpack_request(enc, dec, false, "828684418cf1e3c2e5f23a6ba0ab90f4ff");
    hpack_request(enc, dec, true, "828684be5886a8eb10649cbf");
}
