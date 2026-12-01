// SSH: an OpenSSH key file read, then a client and server in one process.
//
// The key is a fixed Ed25519 key from goose-crypto's tests, as ssh-keygen
// wrote it, so its public line, its fingerprint and even its signature
// print the same every run (Ed25519 signatures are deterministic: this one
// matches Go's x/crypto/ssh byte for byte). The same key then logs in to a
// server that lists it in authorized_keys. Like goose-crypto's TLS, the SSH
// connection does no I/O: `client_feed` and `server_feed` take the bytes
// the other side sent, return bytes to send and a stream of events (channel
// opened, data, exit status) that the application walks with `next_event`.
// The client checks the server's host key against a known_hosts line, then
// runs a command that the server's "application" answers.
//
//   goose run 08-gslib-tour/52_ssh.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import crypto.ssh;
import crypto.ssh.keys;
import crypto.ssh.conn;
import crypto.x509;
import gslib.encoding.hex;

let KEY = """
    -----BEGIN OPENSSH PRIVATE KEY-----
    b3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQAAAAAAAAABAAAAMwAAAAtzc2gtZW
    QyNTUxOQAAACDtresj32CVwFBrQrJlywDyqZl/RQytmBYUkjmZ9babRQAAAJD9sONS/bDj
    UgAAAAtzc2gtZWQyNTUxOQAAACDtresj32CVwFBrQrJlywDyqZl/RQytmBYUkjmZ9babRQ
    AAAEDFaETlt1Hfwc95Bkas2E3/nS1Ihte2prIeIHZUrLgo2+2t6yPfYJXAUGtCsmXLAPKp
    mX9FDK2YFhSSOZn1tptFAAAADHRlc3QgZWQyNTUxOQE=
    -----END OPENSSH PRIVATE KEY-----
    """;
let GO_SIG = "0000000b7373682d65643235353139000000403ff16dfe7b77911e29ddb85135f4a544d0bec283b6d3bb3e9aa7fd4e48d88b468457c8341eb08a07b725ecc4399451a2e2b89ab6dcb8f8ca47ec683288dbd00c";

// The server's application: accept a session, answer "exec" with output and exit status 0.
fn server_app(s: ssh::Conn&, events: const u8[:], out: u8[>..]&) {
    var pos = 0;
    loop {
        let e, ok = ssh::next_event(events, pos);
        if !ok { break; }
        if e.kind == ssh::EV_CHANNEL_OPEN { let a = ssh::channel_accept(s, e.channel, out); }
        if e.kind == ssh::EV_REQUEST {
            var r = e.data;
            if ssh::bytes(events, ssh::get_string(r, events)) != "exec" { continue; }
            let cmd = ssh::bytes(events, ssh::get_string(r, events));
            let a = ssh::channel_reply(s, e.channel, true, out);
            let n = ssh::channel_send(s, e.channel, str("you ran: ", cmd), out);
            let x = ssh::exit_status(s, e.channel, 0, out);
            ssh::channel_close(s, e.channel, out);
        }
    }
}

// Moves bytes both ways until both are quiet; the client's events go to `cev`.
fn pump(c: ssh::Conn&, cc: const ssh::ClientConfig&, s: ssh::Conn&, sc: const ssh::ServerConfig&, to_server: u8[>..]&,
        to_client: u8[>..]&, cev: u8[>..]&) {
    for round in 100 {
        if to_server.len == 0 && to_client.len == 0 { break; }
        var sev: u8[>..] = [];
        let rs = ssh::server_feed(s, sc, to_server, to_client, sev);
        to_server.clear();
        server_app(s, sev, to_client);
        let rc = ssh::client_feed(c, cc, to_client, to_server, cev);
        to_client.clear();
    }
}

fn run() {
    let user, e = ssh::parse_private_key(KEY);
    guard e == ssh::KEY_OK else { print("the key file did not parse"); exit(1); }
    let line = ssh::marshal_authorized_key(user.public, user.comment);
    print(line[..line.len - 1]);
    let fp = ssh::fingerprint_sha256(user.public);
    print(fp, "  (ssh-keygen -l agrees: ", fp == "SHA256:7lbJSVOEH96CVqFePuBv3GVmhyhPyGcVeCwHN5Fu6gw", ")");
    let sig, oks = ssh::sign(user, ssh::SIG_ED25519, "the data signed for ssh.keys' tests");
    print("signature blob ", sig.len, " bytes, ...", hex::to_str(sig[sig.len - 8..]));
    print("  same as Go's (goose-crypto ssh/test/vectors/keys.txt): ", oks && hex::to_str(sig) == GO_SIG);

    let host = ssh::generate_key(x509::KEY_ED25519);
    var sc = ssh::server_config();
    let a1 = ssh::add_host_key(sc, host);
    sc.authorized_keys.append(line);
    var cc = ssh::client_config("alice", "example.com");
    let a2 = ssh::add_key(cc, user);
    cc.known_hosts.append(str("example.com ", ssh::marshal_authorized_key(host.public)));

    var c = ssh::client(cc);
    var s = ssh::server(sc);
    var to_server: u8[>..] = [];
    var to_client: u8[>..] = [];
    var cev:       u8[>..] = [];
    ssh::client_start(c, cc, to_server);  // both sides send their version lines
    ssh::server_start(s, sc, to_client);
    pump(c, cc, s, sc, to_server, to_client, cev);
    guard ssh::connected(c) && ssh::connected(s) else { print("failed: ", c.message, s.message); exit(1); }
    print("connected: ", c.kex_name, ", ", c.cipher_c2s, ", host key ", c.host_key_alg);

    let ch = ssh::open_session(c, to_server);
    pump(c, cc, s, sc, to_server, to_client, cev);
    guard ssh::exec(c, ch, "uname -a", to_server) else { print("no session"); exit(1); }
    cev.clear();
    pump(c, cc, s, sc, to_server, to_client, cev);
    var pos = 0;
    loop {
        let ev, ok = ssh::next_event(cev, pos);
        if !ok { break; }
        if ev.kind == ssh::EV_DATA { print("stdout: ", ssh::bytes(cev, ev.data)); }
        if ev.kind == ssh::EV_EXIT_STATUS { print("exit status ", ev.value); }
    }
}

fn main() {
    run();  // the connections live in run's frame
}
