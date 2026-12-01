// A tiny static file server: gslib's HTTP/1.1 server connection, a C
// socket shim, files from the os module, and a path guard.
//
// With no arguments it runs a self-test: it writes a small site into the
// current directory and feeds canned requests (good ones, missing files,
// path-traversal attempts, a bad method, a malformed request) through the
// same handler a real connection would reach, printing each status line.
// With `serve` it listens on 127.0.0.1 for a browser or curl:
//
//   goose run 09-projects/01_file_server.goose                 the self-test
//   goose build -o build/fs 09-projects/01_file_server.goose
//   ./build/fs serve ./some/dir 8080                           then: curl http://127.0.0.1:8080/
//
// The sockets are POSIX (macOS, Linux): 01_file_server.build compiles
// web/socket.c into the program, for `goose run` and `goose build` alike.

import std;
import os;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.net.http;
import gslib.net.http.conn1;
import web.server;

// Where files are served from. A global, so the handler can see it
// without it being stored in anything: handlers are function values,
// which cannot capture or carry data.
var site_root: u8[>..];

// Percent-decodes `s` into `out`: false on a bad escape.
fn percent_decode(s: const u8[:], out: u8[>..]&) -> bool {
    var i = 0;
    while i < s.len {
        if s[i] != '%' {
            out.push(s[i]);
            i++;
            continue;
        }
        guard i + 2 < s.len else { return false; }
        let hi = ascii::hex_value(s[i + 1]);
        let lo = ascii::hex_value(s[i + 2]);
        guard hi >= 0 && lo >= 0 else { return false; }
        out.push((hi * 16 + lo) as u8);
        i += 3;
    }
    return true;
}

// The file a request target names, relative to the site root, or false
// if the target must not be served. The guard runs on the decoded path, so
// "/%2e%2e/secret" is caught as surely as "/../secret". (A production
// server would also resolve symbolic links and check the result is still
// inside the root.)
fn safe_path(target: const u8[:]) -> u8[>..], bool {
    var path: u8[>..] = [];
    let raw, query, has_query = split_once(target, '?');
    guard raw.len > 0 && raw[0] == '/' && percent_decode(raw, path) else { return path, false; }
    for c in path {
        if c == 0 || c == '\\' { return path, false; }
    }
    var bad = false;
    each_split(path, '/') { if it == ".." { bad = true; } };
    if bad { return path, false; }
    if path[path.len - 1] == '/' { path.append("index.html"); }
    return path, true;
}

fn content_type(path: const u8[:]) -> const u8[:] {
    if ends_with(path, ".html") { return "text/html; charset=utf-8"; }
    if ends_with(path, ".txt") || ends_with(path, ".md") { return "text/plain; charset=utf-8"; }
    if ends_with(path, ".css") { return "text/css"; }
    if ends_with(path, ".json") { return "application/json"; }
    return "application/octet-stream";
}

// Sets an error response with a one-line text body.
fn fail(res: web::Response&, status: i64) {
    res.status = status;
    http::add_field(res.fields, "Content-Type", "text/plain; charset=utf-8");
    format(res.body, status, " ", http::reason_phrase(status), "\n");
}

// The handler: one request in, one response out.
fn serve_file(req: web::Request&, res: web::Response&) {
    guard req.method == "GET" else {
        http::add_field(res.fields, "Allow", "GET");
        fail(res, 405);
        return;
    }
    let path, ok = safe_path(req.target);
    guard ok else { fail(res, 400); return; }
    let full = str(site_root, path);
    guard file_exists(full) && read_file(full, res.body) else { fail(res, 404); return; }
    http::add_field(res.fields, "Content-Type", content_type(path));
}

// One canned request through the handler, and what came back.
fn try_request(raw: const u8[:]) {
    let wire = web::serve_bytes(raw, serve_file);
    let request_line, rest, found = split_once(raw, "\r\n");
    print(request_line, "  ->  ", web::status_line(wire), "  [", web::body_of(wire).len, " bytes]");
}

fn get(path: const u8[:]) -> u8[>..] {
    return str("GET ", path, " HTTP/1.1\r\nHost: localhost\r\n\r\n");
}

fn self_test() {
    // A site, and a file beside it that must stay out of reach.
    guard make_dir("site") && make_dir("site/notes") else { abort("cannot make site/"); }
    write_file("site/index.html", "<h1>hello from goose</h1>\n");
    write_file("site/hello.txt", "plain text\n");
    write_file("site/notes/todo.md", "- write more examples\n");
    write_file("secret.txt", "not for the web\n");
    site_root.append("site");

    try_request(get("/"));
    try_request(get("/hello.txt"));
    try_request(get("/notes/todo.md?download=1"));
    try_request(get("/notes/"));
    try_request(get("/missing.txt"));
    try_request(get("/../secret.txt"));
    try_request(get("/%2e%2e/secret.txt"));
    try_request(get("/notes/..%2f..%2fsecret.txt"));
    try_request(get("/bad%zzescape"));
    try_request("POST /hello.txt HTTP/1.1\r\nHost: localhost\r\nContent-Length: 2\r\n\r\nhi");
    try_request("GET / HTTP/9.9 extra\r\n\r\n");

    // The body really is the file.
    let wire = web::serve_bytes(get("/hello.txt"), serve_file);
    print("body of /hello.txt: ", trim(web::body_of(wire)));
}

fn main() {
    let a = args();
    if a.len >= 2 && a[1] == "serve" {
        site_root.append(if a.len >= 3 { a[2] } else { "." });
        var port: i64 = 8080;
        if a.len >= 4 {
            let p, ok = parse_int(a[3]);
            guard ok && p > 0 && p < 65536 else { abort("usage: 01_file_server serve [DIR] [PORT]"); }
            port = p;
        }
        web::serve_tcp(port as i32, serve_file);
        return;
    }
    self_test();
}
