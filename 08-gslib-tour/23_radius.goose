// RADIUS: an Access-Request and its Access-Accept, as a NAS and a server
// would trade them, with no network.
//
// Both sides share a secret. The request hides the password with it (RFC
// 2865's User-Password), and both packets carry a Message-Authenticator,
// an HMAC-MD5 over the whole packet, as their first attribute: that is
// what stops BlastRADIUS (CVE-2024-3596), and gslib's checks require it.
// The server checks the request and reads the password; the NAS checks
// the answer against the request it sent. Then one changed byte, a wrong
// secret and an answer to another request are all refused.
//
//   goose run 08-gslib-tour/23_radius.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.radius;

let SECRET = "a long random shared secret";

fn main() {
    // The NAS: who logs in, from where, with what password.
    var req = radius::request(radius::ACCESS_REQUEST);
    let ok1 = radius::add(req, radius::USER_NAME, "alice");
    let ok2 = radius::add(req, radius::NAS_IDENTIFIER, "switch-3");
    let ok3 = radius::add_password(req, "correct horse", SECRET);
    let wire = radius::sign_request(req, SECRET);
    print("Access-Request: ", wire.len, " bytes, Message-Authenticator first: ", wire[20] == radius::MESSAGE_AUTHENTICATOR);

    // The server: the request checked, the password recovered.
    let got, e = radius::check_request(wire, SECRET, true);
    guard e == radius::OK else { print("refused: ", radius::error_text(e)); exit(1); }
    let pw, pok = radius::password(got, SECRET);
    print("server: ", radius::get_text(got, radius::USER_NAME), " from ", radius::get_text(got, radius::NAS_IDENTIFIER),
          ", password ", if pok && pw == "correct horse" { "right" } else { "wrong" });
    var resp = radius::response(got, radius::ACCESS_ACCEPT);
    let ok4 = radius::add(resp, radius::REPLY_MESSAGE, "welcome");
    let answer = radius::sign_response(resp, got, SECRET);

    // The NAS: the answer checked against its request.
    let acc, ea = radius::check_response(answer, req, SECRET, true);
    print("NAS: ", if ea == radius::OK { radius::code_name(acc.code) } else { radius::error_text(ea) },
          ", \"", radius::get_text(acc, radius::REPLY_MESSAGE), "\"");

    // What is refused.
    var bad = copy(wire);
    bad[bad.len - 1] ^= 1;
    let b1, e1 = radius::check_request(bad, SECRET, true);
    print("a changed byte: ", radius::error_text(e1));
    let b2, e2 = radius::check_request(wire, "another secret", true);
    print("a wrong secret: ", radius::error_text(e2));
    var other = radius::request(radius::ACCESS_REQUEST);
    let w2 = radius::sign_request(other, SECRET);
    let b3, e3 = radius::check_response(answer, other, SECRET, true);
    print("an answer to another request: ", radius::error_text(e3));
}
