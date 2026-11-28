// web: the HTTP/1.1 plumbing shared by 01_file_server and 02_jwt_api.
//
// gslib's http.conn1 is a sans-I/O server connection: it is handed the
// bytes that arrived and appends the bytes to send to a builder, and never
// touches a socket. So one handler serves both a real socket (serve_tcp)
// and canned requests in memory (serve_bytes), which is how the projects
// test themselves offline.
//
// The handler is a function value, `F(req, res)`. It is passed down as a
// generic parameter, never stored: every call is direct.
namespace web;

import std;
import gslib.net.http;
import gslib.net.http.conn1;

// The socket calls, from web/socket.c (named in each root file's .build).
extern fn web_listen(port: i32) -> i32;
extern fn web_accept(fd: i32) -> i32;
extern fn web_read(fd: i32, buf: u8[:]) -> i64;
extern fn web_write(fd: i32, data: const u8[:]) -> i64;
extern fn web_close(fd: i32);

// A request, as the handler sees it. A root struct, because it owns four
// growable strings at once; an ordinary struct may hold only one, last.
root struct Request {
    method:        u8[>..] = [],
    target:        u8[>..] = [],
    authorization: u8[>..] = [],
    body:          u8[>..] = [],
}

// What the handler fills in: a status, extra header lines, a body.
root struct Response {
    status: i64     = 200,
    fields: u8[>..] = [],
    body:   u8[>..] = [],
}

// Drops the first n bytes of a buffer: what one event consumed.
fn drop(buf: u8[>..]&, n: i64) {
    var rest: u8[>..] = [];
    rest.append(buf[n..]);
    buf.clear();
    buf.append(rest);
}

// Runs the connection over what is in `inbox`: every request that is
// complete is handed to F, and its response appended to `wire`.
fn step<F>(sv: http::ServerConn&, inbox: u8[>..]&, wire: u8[>..]&, req: Request&) {
    var trailer: u8[>..] = [];
    loop {
        let ev, h = http::server_read(sv, inbox, req.body, trailer, wire);
        if ev.kind == http::EV_REQUEST {
            // The head's spans point into inbox, which drop() is about to
            // change: copy out what the handler needs now.
            req.method.clear();
            req.method.append(inbox[h.method.pos..h.method.end]);
            req.target.clear();
            req.target.append(inbox[h.target.pos..h.target.end]);
            req.authorization.clear();
            let auth, has_auth = http::get(inbox, h, "Authorization");
            if has_auth { req.authorization.append(inbox[auth.pos..auth.end]); }
            req.body.clear();
        }
        drop(inbox, ev.used);
        if ev.kind == http::EV_END {
            var res = Response { .. };
            F(req, res);
            http::server_respond(sv, res.status, res.fields, res.body.len, wire);
            http::server_body(sv, res.body, wire);
            http::server_end(sv, "", wire);
        }
        // A malformed request: conn1 has already written the error answer.
        if ev.kind == http::EV_NEED_MORE || ev.kind == http::EV_WAIT || ev.kind == http::EV_CLOSED ||
           ev.kind == http::EV_ERROR {
            break;
        }
    }
}

// The raw response bytes for raw request bytes, with no socket at all.
fn serve_bytes<F>(raw: const u8[:]) -> u8[>..] {
    var sv = http::server_conn(http::server_options());
    var inbox: u8[>..] = [];
    inbox.append(raw);
    var wire: u8[>..] = [];
    var req = Request { .. };
    step(sv, inbox, wire, req, F);
    return wire;
}

// The first line of a response: "HTTP/1.1 200 OK".
fn status_line(wire: const u8[:]) -> const u8[:] {
    let line, rest, found = split_once(wire, "\r\n");
    return line;
}

// The body of a response: everything after the empty line.
fn body_of(wire: const u8[:]) -> const u8[:] {
    let head, body, found = split_once(wire, "\r\n\r\n");
    return body;
}

// Serves 127.0.0.1:port for ever, one connection at a time. A real server
// would hand each connection to a worker (chapter 05); this one stays
// simple.
fn serve_tcp<F>(port: i32) {
    let lfd = web_listen(port);
    guard lfd >= 0 else { abort(str("cannot listen on 127.0.0.1:", port)); }
    print("listening on http://127.0.0.1:", port, "/  (Ctrl-C to stop)");
    var buf: u8[65536] = [0; 65536];
    loop {
        let fd = web_accept(lfd);
        if fd < 0 { continue; }
        var sv = http::server_conn(http::server_options());
        var inbox: u8[>..] = [];
        var wire:  u8[>..] = [];
        var req = Request { .. };
        loop {
            let n = web_read(fd, buf);
            if n <= 0 { break; }
            inbox.append(buf[..n]);
            step(sv, inbox, wire, req, F);
            if wire.len > 0 {
                if web_write(fd, wire) < 0 { break; }
                wire.clear();
            }
            if http::closing(sv) { break; }
        }
        web_close(fd);
    }
}
