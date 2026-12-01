// JWT: issue a signed token, verify it, and watch the checks refuse it.
//
// A token is three base64url parts, header.claims.signature. `jwt::sign`
// takes the claims, an algorithm and a key (`jwk::Key`); `jwt::parse`
// checks the signature with the algorithm *you* name (never trusting the
// token's own header for that), then the `Validator`'s rules: issuer,
// audience, required claims, and expiry against a clock you give it, with
// some skew allowed. A fixed clock makes this example print the same
// every day. With HS256 and a fixed secret the token itself is
// deterministic too; an EdDSA token is shown verifying with a public key.
//
//   goose run 08-gslib-tour/20_jwt.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.jwx;
import gslib.jwx.jwa;
import gslib.jwx.jwk;
import gslib.jwx.jwt;

let NOW: i64 = 1800000000;

fn validator(now: i64) -> jwt::Validator {
    var v = jwt::Validator { .. };
    v.now = now;
    v.skew = 30;
    v.issuer.append("https://auth.example.com");
    v.audience.append("orders-api");
    v.required = jwt::CLAIM_SUB | jwt::CLAIM_EXP;
    return v;
}

fn main() {
    var c = jwt::new_claims();
    c.iss.append("https://auth.example.com");
    c.sub.append("user-42");
    jwt::add_audience(c, "orders-api");
    jwt::set_issued_at(c, NOW);
    jwt::set_expiry(c, NOW + 300);
    jwt::set_string(c, "scope", "orders:read");

    // HS256: one shared secret both signs and verifies (32+ bytes).
    let secret = jwk::from_oct("example HS256 secret, at least 32 bytes");
    let token, e = jwt::sign(c, jwa::HS256, secret);
    guard e == jwx::OK else { abort(jwx::error_text(e)); }
    print("token: ", token);

    var got = jwt::new_claims();
    let r = jwt::parse(token, jwa::HS256, secret, got, validator(NOW + 60));
    let scope, has_scope = jwt::get_string(got, "scope");
    print("a minute later: ", jwx::error_text(r), ", sub ", got.sub, ", scope ", scope);

    // The same token at other times, for another audience, with a bad key.
    var g2 = jwt::new_claims();
    print("an hour later: ", jwx::error_text(jwt::parse(token, jwa::HS256, secret, g2, validator(NOW + 3600))));
    var other = validator(NOW + 60);
    other.audience.clear();
    other.audience.append("admin-api");
    var g3 = jwt::new_claims();
    print("for admin-api: ", jwx::error_text(jwt::parse(token, jwa::HS256, secret, g3, other)));
    let wrong = jwk::from_oct("another HS256 secret, at least 32 bytes");
    var g4 = jwt::new_claims();
    print("wrong secret: ", jwx::error_text(jwt::parse(token, jwa::HS256, wrong, g4, validator(NOW + 60))));

    // EdDSA: the issuer signs with its private key and publishes only the
    // public half; anyone can verify, nobody else can sign.
    let key = jwk::generate_okp(jwa::CRV_ED25519);
    let signed, e2 = jwt::sign(c, jwa::EDDSA, key);
    // The public key goes in a variable: a `const jwk::Key&` parameter
    // binds to a variable, never to a call's temporary result.
    let public = jwk::public_key(key);
    var g5 = jwt::new_claims();
    let r5 = jwt::parse(signed, jwa::EDDSA, public, g5, validator(NOW + 60));
    print("EdDSA token verified with the public key: ", jwx::error_text(r5));
}
