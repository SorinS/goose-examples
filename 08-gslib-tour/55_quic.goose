// QUIC in memory: the Initial keys, a handshake, a stream and an HTTP/3 GET.
//
// QUIC runs TLS 1.3 inside its own packets over UDP and multiplexes many
// streams on one connection, each with its own flow control, so a lost
// packet stalls only the streams it carried. gslib's `quic::Conn` does no
// I/O either: `poll` gives the next datagram to send, `recv` takes one
// that arrived, and time is a number the caller passes (microseconds), so
// `exchange` below plays the network and the clock. Even the very first
// packets are encrypted, under keys anyone can derive from the client's
// chosen connection ID: RFC 9001 Appendix A's ID gives its keys. Then a
// client and server connect, trade a stream, and do an HTTP/3 GET.
//
//   goose run 08-gslib-tour/55_quic.goose
import std;
import gslib from "SorinS/gslib@v0.9.5";
import gslib.quic;
import gslib.quic.packet;
import gslib.quic.conn;
import gslib.quic.http3;
import gslib.quic.qpack;
import gslib.crypto.tls;
import gslib.crypto.tls.handshake;
import gslib.crypto.x509;
import gslib.crypto.x509.keys;
import gslib.crypto.x509.create;
import gslib.encoding.hex;

// Each side's datagrams go to the other until neither has more; the clock
// moves 1 ms a round, and on to the next timer when nothing is in flight.
fn exchange(c: quic::Conn&, cc: const tls::ClientConfig&, s: quic::Conn&, sc: const tls::ServerConfig&, now: i64&) {
    for round in 100 {
        var moved = false;
        loop { let d = quic::poll(c, now); if d.len == 0 { break; } quic::recv(s, sc, d, now); moved = true; }
        loop { let d = quic::poll(s, now); if d.len == 0 { break; } quic::recv(c, cc, d, now); moved = true; }
        now += 1000;
        if !moved {
            let t = quic::next_timeout(c);
            if t != 0 && t <= now + 50000 { now = max(now, t); quic::on_timeout(c, now); }
            let u = quic::next_timeout(s);
            if u != 0 && u <= now + 50000 { now = max(now, u); quic::on_timeout(s, now); }
            if quic::poll(c, now).len == 0 && quic::poll(s, now).len == 0 { return; }
        }
    }
}

fn main() {
    var dcid: u8[>..] = [];
    guard hex::decode(dcid, "8394c8f03e515708") else { exit(1); }
    let ik = quic::initial_keys(dcid, true);
    print("client Initial key ", hex::to_str(ik.key), "  RFC 9001 A.1: ",
          hex::to_str(ik.key) == "1f369613dd76d5467730efcbe3b1a22d" && hex::to_str(ik.iv) == "fa044b2f42a3fd3b46fb255c" &&
          hex::to_str(ik.hp) == "9f50449e04a0e810283a1e9933adedd2");

    // A self-signed certificate for "localhost"; the client trusts it, and
    // both offer HTTP/3 ("h3") by ALPN.
    let k = x509::generate_key(x509::KEY_EC_P256);
    var t, ok = x509::template("CN=localhost", 1700000000, 2000000000);
    x509::add_dns(t.san, "localhost");
    let cert, e = x509::create_certificate(t, x509::marshal_public_key(k), "", k);
    var sc, oks = tls::server_config(cert, x509::marshal_pkcs8(k));
    guard ok && oks && e == x509::OK else { print("cannot make the certificate"); exit(1); }
    tls::add_alpn(sc.alpn, "h3");
    var cc = tls::client_config("localhost", cert);
    cc.now = 1800000000;
    tls::add_alpn(cc.alpn, "h3");

    var now: i64 = 1800000000 * 1000000;
    var c = quic::client(cc, now);
    let first = quic::poll(c, now);
    print("the client's first datagram: ", first.len, " bytes (a client pads its Initials)");
    var s = quic::server(sc, first, now);
    quic::recv(s, sc, first, now);
    exchange(c, cc, s, sc, now);
    print("connected: ", quic::established(c) && quic::established(s), ", ALPN ", quic::alpn(c));

    // A raw bidirectional stream: "ping" one way, "pong" back, each with
    // FIN. (A real HTTP/3 peer takes every such stream as a request; here
    // HTTP/3 has not started yet.)
    let id = quic::open_stream(c, true);
    let w1 = quic::stream_write(c, id, "ping", true);
    exchange(c, cc, s, sc, now);
    let sid = quic::accept_stream(s);
    var got: u8[>..] = [];
    let n1 = quic::stream_read(s, sid, got, 100);
    let w2 = quic::stream_write(s, sid, "pong", true);
    exchange(c, cc, s, sc, now);
    var back: u8[>..] = [];
    let n2 = quic::stream_read(c, id, back, 100);
    print("stream ", id, ": server read ", got, ", client read ", back, ", finished ", quic::stream_finished(c, id));

    // HTTP/3 on the same connection: a GET, answered by the server.
    var hc = quic::h3(false);
    var hs = quic::h3(true);
    let get = quic::h3_send_request(c, hc, "GET", "https", "localhost", "/index", "", "");
    exchange(c, cc, s, sc, now);
    quic::h3_poll(s, hs);
    let rid = quic::h3_next_request(hs);
    print("server: ", quic::h3_field(hs, rid, ":method"), " ", quic::h3_field(hs, rid, ":path"));
    var fields: u8[>..] = [];
    quic::qpack_record(fields, "content-type", "text/plain");
    let sent = quic::h3_respond(s, hs, rid, 200, fields, "hello over HTTP/3");
    exchange(c, cc, s, sc, now);
    quic::h3_poll(c, hc);
    var body: u8[>..] = [];
    quic::h3_take_body(hc, get, body);
    print("client: ", quic::h3_status(hc, get), " ", body, ", done ", quic::h3_done(hc, get));

    quic::close(c, 0, "done");
    exchange(c, cc, s, sc, now);
    let code, app, reason = quic::close_error(s);
    print("the server saw the close: code ", code, ", \"", reason, "\"");
}
