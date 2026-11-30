// WebSocket in memory: the opening handshake, messages, a ping, a close.
//
// A WebSocket starts as an HTTP/1.1 GET with `Upgrade: websocket` and a
// random key; the server proves it speaks the protocol by answering with
// SHA-1(key + a fixed GUID). From then on both sides send frames. A Conn
// with no socket takes bytes with `feed` and leaves what it would send for
// `take_output`, so this program carries the bytes itself. RFC 6455's own
// key ("the sample nonce") gives §1.3's accept value, and the server's
// frames are §5.7's examples byte for byte; a client's frames are masked
// with a random key, so only their lengths are printed. The server's ping
// is answered with a pong by the client's Conn itself, and a close
// carries a code and a reason that the other side echoes.
//
//   goose run 08-gslib-tour/54_websocket.goose
import std;
import gslib from "SorinS/gslib@v0.9.5";
import gslib.net.http;
import gslib.net.http.h1;
import gslib.websocket;
import gslib.websocket.deflate;
import gslib.websocket.handshake;
import gslib.websocket.conn;
import gslib.websocket.server;
import gslib.encoding.hex;

// Moves what `from` would send to `to`; returns the bytes for printing.
fn carry(from: websocket::Conn&, to: websocket::Conn&) -> u8[>..] {
    var b: u8[>..] = [];
    websocket::take_output(from, b);
    websocket::feed(to, b);
    return b;
}

fn main() {
    // The client's request, the server's answer.
    let d = websocket::dialer();
    let key = websocket::new_key("the sample nonce");  // in real use, 16 random bytes
    var req: u8[>..] = [];
    websocket::put_request(req, "app.example", "/chat", key, d);
    print("key ", key, ", accept ", websocket::accept_key(key));
    let lim = http::default_limits();
    let h, n = http::parse_request(req, lim);
    var srv = websocket::Conn { .. };
    let u = websocket::upgrader();
    let e = websocket::upgrade(srv, -1, req, h, req[n..], u);
    var resp: u8[>..] = [];
    websocket::take_output(srv, resp);
    print("server: ", websocket::error_text(e), ", answer has RFC 6455 §1.3's accept: ",
          find(resp, "Sec-WebSocket-Accept: s3pPLMBiTxaQ9kYGzzhZRbK+xOo=\r\n") > 0);
    let rh, rn = http::parse_response(resp, lim);
    let a = websocket::check_response(resp, rh, key, d);
    guard a.err == websocket::OK else { print("client: ", websocket::error_text(a.err)); exit(1); }
    var cl = websocket::Conn { .. };
    websocket::start(cl, true, a.pmd, resp[rn..]);
    print("client: ", rh.status, " Switching Protocols");

    var msg: u8[>..] = [];
    websocket::write_message(cl, websocket::TEXT, "hello from the client");
    websocket::write_message(cl, websocket::BINARY, "\x00\x01\x02\x03");
    let up = carry(cl, srv);
    print("client sent ", up.len, " bytes: two masked frames (6-byte headers)");
    let k1, e1 = websocket::read_message(srv, msg);
    print("server got text   \"", msg, "\"");
    let k2, e2 = websocket::read_message(srv, msg);
    print("server got binary ", hex::to_str(msg), ", binary: ", k2 == websocket::BINARY);

    websocket::write_message(srv, websocket::TEXT, "Hello");
    let down = carry(srv, cl);
    let k3, e3 = websocket::read_message(cl, msg);
    print("server frame ", hex::to_str(down), " (RFC 6455 §5.7: ", hex::to_str(down) == "810548656c6c6f", "), client got \"",
          msg, "\"");

    // A ping from the server; the client's Conn answers it as it reads.
    websocket::ping(srv, "Hello");
    let p = carry(srv, cl);
    let k4, e4 = websocket::read_message(cl, msg);  // nothing but the ping: needs more
    let pong = carry(cl, srv);
    let kp, ep = websocket::read_message(srv, msg);  // the pong, taken in passing
    print("ping ", hex::to_str(p), " (§5.7: ", hex::to_str(p) == "890548656c6c6f", "); masked pong ", pong.len, " bytes");

    // The closing handshake: 1001 going away, echoed.
    websocket::write_close(cl, websocket::CLOSE_GOING_AWAY, "page closed");
    let c1 = carry(cl, srv);
    let k5, e5 = websocket::read_message(srv, msg);
    print("server: ", websocket::error_text(e5), ", code ", srv.close_code, " \"", srv.close_reason, "\"");
    let c2 = carry(srv, cl);
    let k6, e6 = websocket::read_message(cl, msg);
    print("client: ", websocket::error_text(e6), ", code ", cl.close_code, ", closed ", websocket::closed(cl));
}
