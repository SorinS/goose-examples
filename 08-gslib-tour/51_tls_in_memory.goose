// TLS 1.3 in memory: a client and a server in one process, passing bytes.
//
// goose-crypto's TLS does no I/O. `client_feed` and `server_feed` take the
// bytes that arrived and append what must be sent; the program decides how
// they travel. Here `pump` just hands each side's output to the other, so
// the whole handshake runs without a socket (11_tls_client puts the same
// state machine on a TCP connection). A root CA and a certificate for
// example.com are made with x509; the client trusts only that root, and a
// client expecting another host name refuses the same certificate with an
// alert, `c.error` saying why. The default key exchange is the hybrid
// post-quantum X25519MLKEM768; a client offering only X25519 gets that. A
// fixed clock (`cfg.now`) keeps the certificate check reproducible.
//
//   goose run 08-gslib-tour/51_tls_in_memory.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.8";
import crypto.tls;
import crypto.tls.handshake;
import crypto.x509;
import crypto.x509.create;
import crypto.x509.keys;

let NOW: i64 = 1800000000;

// A root CA and a leaf for example.com: the root's DER, the leaf's DER, the leaf's PKCS #8 key.
fn make_pki() -> u8[>..], u8[>..], u8[>..] {
    let root_key = x509::generate_key(x509::KEY_ED25519);
    var rt, ok1 = x509::template("CN=Example Root CA", NOW - 3600, NOW + 86400);
    rt.is_ca = true;
    rt.key_usage = x509::KU_KEY_CERT_SIGN;
    let root, e1 = x509::create_certificate(rt, x509::marshal_public_key(root_key), "", root_key);
    let key = x509::generate_key(x509::KEY_EC_P256);
    var lt, ok2 = x509::template("CN=example.com", NOW - 3600, NOW + 86400);
    lt.key_usage = x509::KU_DIGITAL_SIGNATURE;
    lt.ext_key_usage = x509::EKU_SERVER_AUTH;
    x509::add_dns(lt.san, "example.com");
    let leaf, e2 = x509::create_certificate(lt, x509::marshal_public_key(key), root, root_key);
    guard ok1 && ok2 && e1 == x509::OK && e2 == x509::OK else { print("cannot make the certificates"); exit(1); }
    return root, leaf, x509::marshal_pkcs8(key);
}

// Hands each side's output to the other until neither has more to say;
// capp and sapp collect the application data each side receives.
fn pump(c: tls::Conn&, cc: const tls::ClientConfig&, s: tls::Conn&, sc: const tls::ServerConfig&,
        to_server: u8[>..]&, capp: u8[>..]&, sapp: u8[>..]&) {
    for round in 20 {
        if to_server.len == 0 { break; }
        var to_client: u8[>..] = [];
        let rs = tls::server_feed(s, sc, to_server, to_client, sapp);
        to_server.clear();
        if to_client.len == 0 { break; }
        let rc = tls::client_feed(c, cc, to_client, to_server, capp);
    }
}

fn hex16(v: u16) -> u8[>..] {
    var o: u8[>..] = "0x";
    format_uint(o, v, 16, 4, '0');
    return o;
}

// One connection: handshake, a request and a reply, close.
fn connect(cc: const tls::ClientConfig&, sc: const tls::ServerConfig&) {
    var c = tls::client(cc);
    var s = tls::server(sc);
    var to_server: u8[>..] = [];
    var capp:      u8[>..] = [];
    var sapp:      u8[>..] = [];
    tls::client_start(c, cc, to_server);  // the ClientHello
    pump(c, cc, s, sc, to_server, capp, sapp);
    if !tls::connected(c) {
        // The alert sent (42 is bad_certificate) and the x509 error behind it.
        print("  refused with alert ", c.alert, ": ", x509::error_text(c.error));
        return;
    }
    print("  version ", hex16(tls::version(c)), ", suite ", hex16(c.suite.id), ", group ", hex16(c.group),
          ", verified ", tls::peer_verified(c));
    guard tls::send(c, "GET / HTTP/1.1\r\n\r\n", to_server) else { print("send failed"); exit(1); }
    pump(c, cc, s, sc, to_server, capp, sapp);
    var to_client: u8[>..] = [];
    guard tls::send(s, "HTTP/1.1 200 OK\r\n\r\nhello", to_client) else { print("send failed"); exit(1); }
    let r = tls::client_feed(c, cc, to_client, to_server, capp);
    print("  server read ", sapp.len, " bytes, client read \"", capp[capp.len - 5..], "\"");
    tls::close(c, to_server);
    pump(c, cc, s, sc, to_server, capp, sapp);
    print("  server saw close_notify: ", tls::closed(s) && s.alert == tls::ALERT_CLOSE_NOTIFY);
}

fn main() {
    let root, leaf, key = make_pki();
    let sc, ok = tls::server_config(leaf, key);
    guard ok else { print("bad server key"); exit(1); }

    var cc = tls::client_config("example.com", root);  // trust this root only
    cc.now = NOW + 60;
    print("defaults (0x11ec = X25519MLKEM768, 0x1301 = TLS_AES_128_GCM_SHA256):");
    connect(cc, sc);

    var classic = copy(cc);
    classic.groups.clear();
    classic.groups.push(tls::GROUP_X25519);
    print("client offering X25519 only (0x001d):");
    connect(classic, sc);

    var other = tls::client_config("www.example.org", root);
    other.now = NOW + 60;
    print("client expecting www.example.org:");
    connect(other, sc);
}
