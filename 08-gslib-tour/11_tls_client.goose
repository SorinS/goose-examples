// A TLS 1.3 client: HTTPS GET of https://example.com/, with I/O kept apart.
//
// goose-crypto's TLS does no I/O of its own ("sans-I/O"): the connection
// object turns bytes received into bytes to send and application data, and
// the program moves those bytes over a socket (`net::dial/read/write`). The
// same code could run over a pipe, a test buffer or a proxy. The server's
// certificate is checked against the system's root CAs and the host name.
//
// Needs the network, so the tests only type-check and build it:
//
//   goose run 08-gslib-tour/11_tls_client.goose
//
// test: network
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.tls;
import crypto.tls.handshake;
import gslib.net;

// Sends whatever the connection produced, then empties the buffer.
fn flush(fd: i64, out: u8[>..]&) {
    if out.len == 0 { return; }
    guard net::write(fd, out, 10000) >= 0 else { abort("write failed"); }
    out.clear();
}

fn main() {
    let host = "example.com";
    var cc = tls::client_config(host, "");      // no roots given: the system's
    tls::add_alpn(cc.alpn, "http/1.1");
    var c = tls::client(cc);

    let fd = net::dial(host, 443, 10000);
    guard fd >= 0 else { abort(str("cannot connect to ", host)); }
    defer net::close(fd);

    var out: u8[>..]   = [];                    // bytes for the socket
    var app: u8[>..]   = [];                    // decrypted data from the server
    var buf: u8[16384] = [0; 16384];
    tls::client_start(c, cc, out);              // the ClientHello
    var sent = false;
    loop {
        flush(fd, out);
        if tls::connected(c) && !sent {
            let req = str("GET / HTTP/1.1\r\nHost: ", host, "\r\nConnection: close\r\n\r\n");
            guard tls::send(c, req, out) else { abort("send failed"); }
            sent = true;
            continue;
        }
        if tls::failed(c) || tls::closed(c) { break; }
        let n = net::read(fd, buf, 10000);
        if n <= 0 { break; }                    // end of stream, timeout or error
        tls::client_feed(c, cc, buf[..n], out, app);
    }
    flush(fd, out);
    guard sent else { abort(str("handshake failed: alert ", c.alert, ", x509 error ", c.error)); }

    let status, rest, found = split_once(app, "\r\n");
    print(status);                              // HTTP/1.1 200 OK
    print(app.len, " bytes received over TLS 1.3: ", tls::version(c) == 0x0304);
}
