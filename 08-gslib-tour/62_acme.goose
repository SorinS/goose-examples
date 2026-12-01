// ACME: what a client computes before it talks to a CA, checked offline.
//
// ACME (RFC 8555, Let's Encrypt's protocol) names an account by its key.
// The key's RFC 7638 thumbprint, a SHA-256 over its public members in a
// fixed order, ties each challenge to it: http-01 serves "token.thumbprint"
// (the key authorization) and dns-01 publishes that string's SHA-256 as a
// TXT record. Every request is a flattened JWS whose protected header holds
// the URL and a one-use nonce from the server, so a request cannot be
// replayed or sent elsewhere. Here the keys come from the RFCs, so all
// of it is reproducible: Ed25519 signatures are deterministic, so even
// the signed request comes out the same on every run.
//
//   goose run 08-gslib-tour/62_acme.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.acme;
import gslib.jwx;
import gslib.jwx.jwa;
import gslib.jwx.jwk;
import gslib.jwx.jws;

// RFC 7638 §3.1's RSA public key, and RFC 8037 A.1's Ed25519 private key.
let RFC7638_KEY = "{\"kty\":\"RSA\",\"e\":\"AQAB\",\"n\":\"0vx7agoebGcQSuuPiLJXZptN9nndrQmbXEps2aiAFbWhM78LhWx4cbbfAAtVT86zwu1RK7aPFFxuhDR1L6tSoc_BJECPebWKRXjBZCiFV4n3oknjhMstn64tZ_2W-5JsGY4Hc5n9yBXArwl93lqt7_RN5w6Cf0h4QyQ5v-65YGjQR0_FDW2QvzqY368QQMicAtaSqzs8KJZgnYb9c7d0zgdAZHzu6qMQvRL5hajrn1n91CbOpbISD08qNLyrdkt-bFTWhAI4vMQFh6WeZu0fM4lFd2NcRwr3XPksINHaQ-G_xBniIqbw0Ls1jF44-csFCur-kEgU8awapJzKnqDKgw\"}";
let ED_KEY = "{\"kty\":\"OKP\",\"crv\":\"Ed25519\",\"d\":\"nWGxne_9WmC6hEr0kuwsxERJxWl7MmkZcDusAxyuf2A\",\"x\":\"11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo\"}";

fn main() {
    // The thumbprint and both challenge responses for RFC 8555 §8.3's token.
    // (The RSA key is only public, so it goes into a.key directly; set_key
    // takes only a key that can sign.)
    var a = acme::Client { .. };
    let rsa, e1 = jwk::parse(RFC7638_KEY);
    guard e1 == jwx::OK else { print(jwx::error_text(e1)); exit(1); }
    a.key = rsa;
    print("thumbprint ", jwk::thumbprint_b64(rsa));
    print("  RFC 7638 §3.1: ", jwk::thumbprint_b64(rsa) == "NzbLsXh8uDCcd-6MNwXF4W_7noWXFZAfHkxZsRGC9Xs");
    let token = "evaGxfADs6pSRb2LAv9IZf17Dt3juxGJ-PCt92wr-oA";
    print("http-01 at ", acme::http01_path(token));
    print("  serves   ", acme::key_authorization(a, token));
    print("dns-01  TXT at ", acme::dns01_name("*.example.org"));
    print("  value   ", acme::dns01_value(a, token));
    print("  as gslib's tests: ", acme::dns01_value(a, token) == "ZTRx1Ckl1-tM05o5zaizTTA0yUy5AGereMgSNWC6Ll8");
    print("public key as account key: ", acme::error_text(acme::set_key(a, rsa)));

    // An Ed25519 account key; first RFC 8037 A.4's signature, to see that
    // the same key and message always give the same signature.
    var b = acme::Client { .. };
    let ed, e2 = jwk::parse(ED_KEY);
    guard e2 == jwx::OK && acme::set_key(b, ed) == acme::OK else { print("Ed25519 key refused"); exit(1); }
    print("Ed25519 thumbprint ", jwk::thumbprint_b64(ed));
    print("  RFC 8037 A.3: ", jwk::thumbprint_b64(ed) == "kPrK_qmxVWaYVA9wwBF6Iuo3vVzz7TxHCTwXBygrS4k");
    let compact, e3 = jws::sign("Example of Ed25519 signing", jwa::EDDSA, ed);
    print("  RFC 8037 A.4: ", e3 == jwx::OK && compact == "eyJhbGciOiJFZERTQSJ9.RXhhbXBsZSBvZiBFZDI1NTE5IHNpZ25pbmc.hgyY0il_MGCjP0JzlnLWG1PPOt7-09PGcvMg3AIbQR6dWbhijcNR4ki4iylGjg5BhVsPt9g7sVvpAr_MuM0KAg");

    // newAccount, with the nonce a server would have handed out. A new
    // account carries its public key ("jwk"); later requests name it "kid".
    b.nonce.append("oFvnlFP1wIhRlYS2jTaXbA");
    let body, err = acme::sign_request(b, "https://acme.example.org/new-account", "{\"termsOfServiceAgreed\":true}", true);
    guard err == acme::OK else { print(acme::error_text(err)); exit(1); }
    var m = jws::Message { .. };
    guard jws::parse(m, body) == jwx::OK else { print("not a JWS"); exit(1); }
    let header, ok = jwx::b64_decode(jws::protected_text(m, 0));
    print("protected header ", header);
    print("payload          ", m.payload);
    print("signature        ", jwx::b64_encode(m.sigs[0].sig[..16]), "... (", m.sigs[0].sig.len, " bytes)");

    // The server checks it by the key it carries; one changed byte and it fails.
    print("server verifies: ", jwx::error_text(jws::verify_signature(m, 0, jwa::EDDSA, m.sigs[0].header.jwk)));
    var bad = body;
    let at = find(bad, "\"payload\":\"eyJ0") + 14;      // base64url of {"t...
    bad[at] = '1';                                       // now {"u...
    var m2 = jws::Message { .. };
    let pe = jws::parse(m2, bad);
    print("payload altered: ",
          jwx::error_text(if pe == jwx::OK { jws::verify_signature(m2, 0, jwa::EDDSA, m2.sigs[0].header.jwk) } else { pe }));
}
