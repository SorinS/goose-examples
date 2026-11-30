// A JWT-protected JSON API: a login route that checks a bcrypt password
// and issues an HS256 JSON Web Token (gslib jwx), protected routes that
// verify the token from the Authorization header, the standard library's
// json reader and writer, and the shared HTTP plumbing of web/server.goose.
//
// With no arguments it runs a self-test: a client logs in, calls the API
// with and without its token, with a forged one, with a user's token on
// the admin route, and once the token has expired. The server's clock is
// a variable, so the run prints the same every time. With `serve` it
// listens on 127.0.0.1:
//
//   goose run 09-projects/02_jwt_api.goose
//   goose build -o build/api 09-projects/02_jwt_api.goose && ./build/api serve 8081
//   curl -s -d '{"user":"ada","password":"lovelace"}' http://127.0.0.1:8081/login
//   curl -s -H "Authorization: Bearer <token>" http://127.0.0.1:8081/api/me
//
// The signing key is a fixed demo secret so the output is reproducible;
// a real service loads its key from outside the source code.

import std;
import os;
import json;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import gslib.net.http;
import gslib.net.http.conn1;
import crypto.bignum;
import crypto.bignum.bcrypt;
import gslib.jwx;
import gslib.jwx.jwa;
import gslib.jwx.jwk;
import gslib.jwx.jwt;
import web.server;

let ISSUER = "https://api.example.com";
let TOKEN_LIFETIME: i64 = 15 * 60;

// The server's clock. The self-test sets it; `serve` reads the real time.
var now: i64 = 1800000000;
var live_clock = false;

// A user: a name, a role, and a bcrypt hash (salt and cost inside it).
struct User { name: u8[..16], role: u8[..8], hash: u8[..60] }

var users: User[>..];
// The HS256 key. jwk::Key is a fixed-size struct, so a global holds it.
var key: jwk::Key;

fn add_user(name: const u8[:], role: const u8[:], password: const u8[:]) {
    // Cost 4 is bcrypt's minimum, to keep the demo fast; use 10 or more.
    let h, ok = bignum::bcrypt_hash(password, 4);
    guard ok else { abort("bcrypt_hash failed"); }
    users.push(User { name: name, role: role, hash: h });
}

fn find_user(name: const u8[:]) -> User? {
    for &u in users {
        if u.name == name { return u; }
    }
    return null;
}

// Sets a JSON error response.
fn fail(res: web::Response&, status: i64, message: const u8[:]) {
    res.status = status;
    if status == 401 { http::add_field(res.fields, "WWW-Authenticate", "Bearer"); }
    http::add_field(res.fields, "Content-Type", "application/json");
    res.body.append("{");
    json::format_key(res.body, "error");
    json::format_string(res.body, message);
    res.body.append("}");
}

// POST /login {"user": ..., "password": ...} -> {"token": ...}
fn login(req: web::Request&, res: web::Response&) {
    var user:     u8[>..] = [];
    var password: u8[>..] = [];
    var scratch:  u8[>..] = [];
    var r = json::reader(req.body);
    json::each_member(r) { k =>
        if k == "user" { user.append(json::read_string(r, scratch)); }
        else if k == "password" { password.append(json::read_string(r, scratch)); }
        else { json::skip(r); }
    };
    guard json::finish(r) else { fail(res, 400, json::message(r)); return; }
    let u = find_user(user);
    // The same answer for an unknown user and a wrong password.
    guard u && bignum::bcrypt_verify(u.hash, password) else { fail(res, 401, "bad user or password"); return; }

    var c = jwt::new_claims();
    c.iss.append(ISSUER);
    c.sub.append(u.name);
    jwt::set_issued_at(c, now);
    jwt::set_expiry(c, now + TOKEN_LIFETIME);
    jwt::set_string(c, "role", u.role);
    let token, e = jwt::sign(c, jwa::HS256, key);
    guard e == jwx::OK else { fail(res, 500, jwx::error_text(e)); return; }
    http::add_field(res.fields, "Content-Type", "application/json");
    res.body.append("{");
    json::format_key(res.body, "token");
    json::format_string(res.body, token);
    res.body.append("}");
}

// The claims of the request's bearer token, or a 401 already written.
fn authenticate(req: web::Request&, res: web::Response&, c: jwt::Claims&) -> bool {
    let scheme, token, has_token = split_once(req.authorization, ' ');
    guard has_token && scheme == "Bearer" else { fail(res, 401, "missing bearer token"); return false; }
    var v = jwt::Validator { .. };
    v.now = now;
    v.issuer.append(ISSUER);
    v.required = jwt::CLAIM_SUB | jwt::CLAIM_EXP;
    let e = jwt::parse(token, jwa::HS256, key, c, v);
    guard e == jwx::OK else { fail(res, 401, jwx::error_text(e)); return false; }
    return true;
}

// The router: the one function both the socket and the self-test call.
fn route(req: web::Request&, res: web::Response&) {
    if live_clock { now = time_ns() / 1000000000; }
    if req.method == "POST" && req.target == "/login" { login(req, res); return; }
    guard req.method == "GET" else { fail(res, 405, "method not allowed"); return; }
    if req.target != "/api/me" && req.target != "/api/admin" { fail(res, 404, "no such route"); return; }
    var c = jwt::new_claims();
    guard authenticate(req, res, c) else { return; }
    let role, has_role = jwt::get_string(c, "role");
    if req.target == "/api/admin" && role != "admin" { fail(res, 403, "admins only"); return; }
    http::add_field(res.fields, "Content-Type", "application/json");
    res.body.append("{");
    json::format_key(res.body, "user");
    json::format_string(res.body, c.sub);
    res.body.append(",");
    json::format_key(res.body, "role");
    json::format_string(res.body, role);
    res.body.append(",");
    json::format_key(res.body, "expires_in");
    json::format_int(res.body, c.exp - now);
    res.body.append("}");
}

// A client's request through the router; prints the status and body.
fn call(method: const u8[:], target: const u8[:], token: const u8[:], body: const u8[:]) -> u8[>..] {
    var raw: u8[>..] = [];
    format(raw, method, " ", target, " HTTP/1.1\r\nHost: api.example.com\r\n");
    if token.len > 0 { format(raw, "Authorization: Bearer ", token, "\r\n"); }
    format(raw, "Content-Length: ", body.len, "\r\n\r\n", body);
    let wire = web::serve_bytes(raw, route);
    let answer = web::body_of(wire);
    print(method, " ", target, if token.len > 0 { " (with token)" } else { "" }, "  ->  ",
          web::status_line(wire)[9..], "  ", answer);
    // The answer is a view into `wire`, which dies with this call: return
    // a string of its own.
    var out: u8[>..] = [];
    out.append(answer);
    return out;
}

// The value of "token" in a login answer.
fn token_of(answer: const u8[:]) -> u8[>..] {
    var token:   u8[>..] = [];
    var scratch: u8[>..] = [];
    var r = json::reader(answer);
    json::each_member(r) { k => if k == "token" { token.append(json::read_string(r, scratch)); } else { json::skip(r); } };
    return token;
}

fn self_test() {
    call("POST", "/login", "", "{\"user\":\"ada\",\"password\":\"babbage\"}");
    let ada = token_of(call("POST", "/login", "", "{\"user\":\"ada\",\"password\":\"lovelace\"}"));
    let bob = token_of(call("POST", "/login", "", "{\"user\":\"bob\",\"password\":\"builder\"}"));
    print("ada's token: ", ada.len, " bytes, ", split(ada, '.').len, " dot-separated parts");
    call("GET", "/api/me", "", "");
    call("GET", "/api/me", ada, "");
    call("GET", "/api/admin", ada, "");
    call("GET", "/api/admin", bob, "");
    // Flip one character of the signature: the HMAC no longer matches.
    var forged = copy(ada);
    forged[forged.len - 2] = if forged[forged.len - 2] == 'A' { 'B' } else { 'A' };
    call("GET", "/api/me", forged, "");
    call("POST", "/login", "", "{\"user\": oops}");
    call("GET", "/nowhere", ada, "");
    now += TOKEN_LIFETIME + 1;
    call("GET", "/api/me", ada, "");
}

fn main() {
    key = jwk::from_oct("demo secret: 32 bytes, not real!");
    add_user("ada", "admin", "lovelace");
    add_user("bob", "user", "builder");
    let a = args();
    if a.len >= 2 && a[1] == "serve" {
        var port: i64 = 8081;
        if a.len >= 3 {
            let p, ok = parse_int(a[2]);
            guard ok && p > 0 && p < 65536 else { abort("usage: 02_jwt_api serve [PORT]"); }
            port = p;
        }
        live_clock = true;
        web::serve_tcp(port as i32, route);
        return;
    }
    self_test();
}
