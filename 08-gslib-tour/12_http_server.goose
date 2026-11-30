// A tiny HTTP/1.1 server on http://127.0.0.1:8080/, one request at a time.
//
// gslib's HTTP/1.1 connection (`http::server_conn`) is sans-I/O like its
// TLS: the program reads socket bytes into a buffer, asks the connection
// what they hold (`server_read` gives events: a request head, body data,
// the end), and writes the response it builds with `server_respond`,
// `server_body` and `server_end`. The listening socket is gslib's net
// (`net::listen`, `net::accept`).
//
// It runs until stopped, so the tests only type-check and build it:
//
//   goose run 08-gslib-tour/12_http_server.goose     then: curl http://127.0.0.1:8080/hello
//
// test: network
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import gslib.net;
import gslib.net.http;
import gslib.net.http.conn1;

// Reads one request from connection `c`: its method and target, and
// whether it arrived whole.
fn read_request(c: i64, hc: http::ServerConn&, method: u8[>..]&, target: u8[>..]&) -> bool {
    var raw:     u8[16384] = [0; 16384];
    var buf:     u8[>..]   = [];
    var body:    u8[>..]   = [];
    var trailer: u8[>..]   = [];
    var out:     u8[>..]   = [];
    loop {
        let n = net::read(c, raw, 10000);
        if n <= 0 { return false; }
        buf.append(raw[..n]);
        loop {
            let ev, h = http::server_read(hc, buf, body, trailer, out);
            if ev.kind == http::EV_REQUEST {
                method.append(buf[h.method.pos..h.method.end]);
                target.append(buf[h.target.pos..h.target.end]);
            }
            if ev.kind == http::EV_ERROR || ev.kind == http::EV_CLOSED { return false; }
            var rest: u8[>..] = [];               // keep what the event did not use
            rest.append(buf[ev.used..]);
            buf.clear();
            buf.append(rest);
            if (ev.kind == http::EV_REQUEST || ev.kind == http::EV_END) && http::request_complete(hc) { return true; }
            if ev.kind == http::EV_NEED_MORE || ev.kind == http::EV_WAIT { break; }
        }
    }
}

fn main() {
    let fd = net::listen("127.0.0.1", 8080);
    guard fd >= 0 else { abort("cannot listen on 127.0.0.1:8080"); }
    print("serving http://127.0.0.1:8080/");
    var served = 0;
    loop {
        let c = net::accept(fd, 1000);
        if c < 0 { continue; }                     // a timeout: wait again
        var hc = http::server_conn(http::server_options());
        var method: u8[>..] = [];
        var target: u8[>..] = [];
        if read_request(c, hc, method, target) {
            served++;
            let found = target == "/" || target == "/hello";
            let body = if found { str("hello from goose, request ", served, "\n") } else { str("not found\n") };
            var fields: u8[>..] = [];
            http::add_field(fields, "Content-Type", "text/plain; charset=utf-8");
            var out: u8[>..] = [];
            http::server_respond(hc, if found { 200 } else { 404 }, fields, body.len, out);
            http::server_body(hc, body, out);
            http::server_end(hc, "", out);
            net::write(c, out, 10000);
            print(method, " ", target, " -> ", if found { 200 } else { 404 });
        }
        net::close(c);
    }
}
