// JWK and JWE: keys as JSON, their thumbprints, and encrypted tokens.
//
// A JSON Web Key is a key written as a JSON object ("kty", "n", "e", or
// "crv", "x", ...). Its RFC 7638 thumbprint is a SHA-256 over the required
// members in a fixed order, so the same key always gets the same name,
// however its JSON was laid out. A JSON Web Encryption token is five
// base64url parts: header, encrypted key, IV, ciphertext, tag. "alg" says
// how the random content key reaches the recipient (A128KW wraps it under
// a shared key; ECDH-ES+A256KW agrees a key with the recipient's public
// key, then wraps), "enc" how the content is sealed (A128GCM, A256GCM).
// The checks: the RFCs' thumbprints, and RFC 7520's cookbook token opened
// with its key. A fresh encryption is random, so only whether it opens is
// printed; a wrong key and a changed byte are refused.
//
//   goose run 08-gslib-tour/58_jwe_jwk.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import gslib.jwx;
import gslib.jwx.jwa;
import gslib.jwx.jwk;
import gslib.jwx.jwe;

// RFC 7638 §3.1's RSA key, and RFC 8037 A.1's Ed25519 key.
let RSA_KEY = "{\"kty\":\"RSA\",\"n\":\"0vx7agoebGcQSuuPiLJXZptN9nndrQmbXEps2aiAFbWhM78LhWx4cbbfAAtVT86zwu1RK7aPFFxuhDR1L6tSoc_BJECPebWKRXjBZCiFV4n3oknjhMstn64tZ_2W-5JsGY4Hc5n9yBXArwl93lqt7_RN5w6Cf0h4QyQ5v-65YGjQR0_FDW2QvzqY368QQMicAtaSqzs8KJZgnYb9c7d0zgdAZHzu6qMQvRL5hajrn1n91CbOpbISD08qNLyrdkt-bFTWhAI4vMQFh6WeZu0fM4lFd2NcRwr3XPksINHaQ-G_xBniIqbw0Ls1jF44-csFCur-kEgU8awapJzKnqDKgw\",\"e\":\"AQAB\",\"alg\":\"RS256\",\"kid\":\"2011-04-29\"}";
let ED_KEY = "{\"kty\":\"OKP\",\"crv\":\"Ed25519\",\"d\":\"nWGxne_9WmC6hEr0kuwsxERJxWl7MmkZcDusAxyuf2A\",\"x\":\"11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo\"}";

// RFC 7520 §5.8: A128KW and A128GCM, its key and its compact output.
let KW_KEY = "{\"kty\":\"oct\",\"kid\":\"81b20965-8332-43d9-a468-82160ad91ac8\",\"use\":\"enc\",\"alg\":\"A128KW\",\"k\":\"GZy6sIZ6wl9NJOKB-jnmVQ\"}";
let TOKEN = "eyJhbGciOiJBMTI4S1ciLCJraWQiOiI4MWIyMDk2NS04MzMyLTQzZDktYTQ2OC04MjE2MGFkOTFhYzgiLCJlbmMiOiJBMTI4R0NNIn0.CBI6oDw8MydIx1IBntf_lQcw2MmJKIQx.Qx0pmsDa8KnJc9Jo.AwliP-KmWgsZ37BvzCefNen6VTbRK3QMA4TkvRkH0tP1bTdhtFJgJxeVmJkLD61A1hnWGetdg11c9ADsnWgL56NyxwSYjU1ZEHcGkd3EkU0vjHi9gTlb90qSYFfeF0LwkcTtjbYKCsiNJQkcIp1yeM03OmuiYSoYJVSpf7ej6zaYcMv3WwdxDFl8REwOhNImk2Xld2JXq6BR53TSFkyT7PwVLuq-1GwtGHlQeg7gDT6xW0JqHDPn_H-puQsmthc9Zg0ojmJfqqFvETUxLAF-KjcBTS5dNy6egwkYtOt8EIHK-oEsKYtZRaa8Z7MOZ7UGxGIMvEmxrGCPeJa14slv2-gaqK0kEThkaSqdYw0FkQZF.ER7MWJZ1FBI_NKvn7Zb1Lw";

fn parsed(text: const u8[:]) -> jwk::Key {
    let k, e = jwk::parse(text);
    guard e == jwx::OK else { print("bad JWK: ", jwx::error_text(e)); exit(1); }
    return k;
}

fn main() {
    let rsa = parsed(RSA_KEY);
    print("RSA key ", rsa.kid, ": ", jwk::rsa_bits(rsa), " bits, thumbprint ", jwk::thumbprint_b64(rsa));
    print("  RFC 7638 §3.1: ", jwk::thumbprint_b64(rsa) == "NzbLsXh8uDCcd-6MNwXF4W_7noWXFZAfHkxZsRGC9Xs");
    let ed = parsed(ED_KEY);
    print("Ed25519 key, thumbprint ", jwk::thumbprint_b64(ed));
    print("  RFC 8037 A.3: ", jwk::thumbprint_b64(ed) == "kPrK_qmxVWaYVA9wwBF6Iuo3vVzz7TxHCTwXBygrS4k");
    let ed_public = jwk::public_key(ed);  // a variable: a const& never binds a temporary
    print("public half: ", jwk::marshal(ed_public));

    // The cookbook's token, opened with its key; the algorithm is the one
    // we expect, never taken from the token's own header.
    let kw = parsed(KW_KEY);
    let text, e1 = jwe::decrypt(TOKEN, jwa::A128KW, kw);
    print("RFC 7520 §5.8 opened: ", jwx::error_text(e1), ", \"", text[..34], "...\"");
    let other = jwk::from_oct("0123456789abcdef");
    let x, e2 = jwe::decrypt(TOKEN, jwa::A128KW, other);
    print("  with another key: ", jwx::error_text(e2));

    // To a recipient's X25519 public key: ECDH-ES+A256KW with A256GCM.
    let bob = jwk::generate_okp(jwa::CRV_X25519);
    let bob_public = jwk::public_key(bob);
    let token, e3 = jwe::encrypt("meet at the usual place", jwa::ECDH_ES_A256KW, jwa::A256GCM, bob_public);
    guard e3 == jwx::OK else { print("encrypt: ", jwx::error_text(e3)); exit(1); }
    let got, e4 = jwe::decrypt(token, jwa::ECDH_ES_A256KW, bob);
    print("ECDH-ES+A256KW: ", split(token, '.').len, " parts, Bob reads \"", got, "\"");
    let eve = jwk::generate_okp(jwa::CRV_X25519);
    let y, e5 = jwe::decrypt(token, jwa::ECDH_ES_A256KW, eve);
    print("  Eve's key: ", jwx::error_text(e5));

    // "dir": the shared key is the content key itself; a changed byte is refused.
    let shared = jwk::generate_oct(16);
    let t2, e6 = jwe::encrypt("attack at dawn", jwa::DIRECT, jwa::A128GCM, shared);
    var bad: u8[>..] = [];
    bad.append(t2);
    bad[bad.len - 30] = if bad[bad.len - 30] == 'A' { 'B' } else { 'A' };
    let z, e7 = jwe::decrypt(bad, jwa::DIRECT, shared);
    print("dir + A128GCM, a byte changed: ", jwx::error_text(e7));
}
