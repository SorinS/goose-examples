// OAuth and OpenID Connect: a login's pieces made and checked offline.
//
// A login sends the user's browser to the authorization server with a
// state (so the redirect back is ours), a nonce (so the ID token is for
// this login) and a PKCE challenge (RFC 7636): the SHA-256 of a secret
// verifier that only the token request reveals, so a stolen code is
// useless. The server answers with tokens; the ID token is a JWT the
// client must check itself: signature by the issuer's published keys,
// iss, aud, nonce, expiry and at_hash, which binds the access token to
// it. `new_auth_request` makes random state, nonce and verifier; here
// they are fixed, the issuer's key is RFC 8037's Ed25519 key and the
// clock is `c.now`, so the output is the same on every run.
//
//   goose run 08-gslib-tour/63_oauth.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.6";
import gslib.oauth;
import gslib.oauth.oidc;
import gslib.jwx;
import gslib.jwx.jwa;
import gslib.jwx.jwk;
import gslib.jwx.jws;
import gslib.net.http.client;

let NOW: i64 = 1800000000;
let ISSUER_KEY = "{\"kty\":\"OKP\",\"crv\":\"Ed25519\",\"kid\":\"op-1\",\"d\":\"nWGxne_9WmC6hEr0kuwsxERJxWl7MmkZcDusAxyuf2A\",\"x\":\"11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo\"}";

fn main() {
    // RFC 7636 Appendix B: the verifier and the challenge sent for it.
    let challenge = oauth::pkce_challenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk");
    print("PKCE S256 ", challenge, "\n  RFC 7636 App. B: ", challenge == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM");

    var c = oauth::Client { .. };
    let meta, ok = oauth::read_metadata("{\"issuer\":\"https://login.example.test\",\"authorization_endpoint\":\"https://login.example.test/authorize\",\"token_endpoint\":\"https://login.example.test/token\"}");
    guard ok && oauth::set_public(c, "native-app") == oauth::OK else { print("bad metadata"); exit(1); }
    c.meta = meta;
    c.now = NOW;

    var ar = oauth::AuthRequest { .. };
    ar.state.append("af0ifjsldkj");
    ar.nonce.append("n-0S6_WzA2Mj");
    ar.verifier.append("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk");
    ar.redirect_uri.append("http://127.0.0.1:8400/callback");
    ar.scope.append("openid email");
    print("send the user to:\n  ", oauth::authorization_url(c, ar));

    // The redirect back: the state must be ours.
    let code, err = oauth::parse_callback(c, ar, "/callback?code=SplxlOBeZQQYbYS6WxSbIA&state=af0ifjsldkj");
    print("code: ", code, " (", oauth::error_text(err), ")");
    let x, ferr = oauth::parse_callback(c, ar, "/callback?code=x&state=someone-elses");
    print("another state: ", oauth::error_text(ferr));

    // The issuer signs an ID token; the client knows its key from a JWKS.
    let ik, kerr = jwk::parse(ISSUER_KEY);
    guard kerr == jwx::OK else { print(jwx::error_text(kerr)); exit(1); }
    var set: jwk::Key[>..] = [];
    set.push(jwk::public_key(ik));
    guard oauth::set_keys(c, jwk::marshal_set(set, false)) == oauth::OK else { print("bad JWKS"); exit(1); }
    let access = "SlAV32hkKG";
    let claims = str("{\"iss\":\"https://login.example.test\",\"sub\":\"alice\",\"aud\":\"native-app\",\"exp\":", NOW + 300,
                     ",\"iat\":", NOW, ",\"nonce\":\"n-0S6_WzA2Mj\",\"at_hash\":\"", oauth::token_hash(jwa::EDDSA, access),
                     "\",\"email\":\"alice@example.test\"}");
    var h = jws::Header { .. };
    h.alg = jwa::EDDSA;
    h.kid.append("op-1");
    let id_token, serr = jws::sign_with(claims, ik, h);
    guard serr == jwx::OK else { print(jwx::error_text(serr)); exit(1); }

    // The token response, as the token endpoint would send it.
    let t, tok = oauth::read_token(str("{\"access_token\":\"", access, "\",\"token_type\":\"Bearer\",\"expires_in\":3600,\"id_token\":\"",
                                       id_token, "\"}"), c.now);
    guard tok else { print("bad token response"); exit(1); }
    print("token response: ", t.token_type, ", expires at now + ", t.expires_at - NOW, " s, ID token ", t.id_token.len, " bytes");

    var hc = http::Client { .. };
    let id, ierr = oauth::validate_id_token(c, hc, t.id_token, ar.nonce, t.access_token);
    let email, has = oauth::claim_string(id.claims, "email");
    print("ID token: ", oauth::error_text(ierr), ", sub ", id.sub, ", email ", email);
    let r1, e1 = oauth::validate_id_token(c, hc, t.id_token, "another login's nonce", t.access_token);
    print("  for another login: ", oauth::error_text(e1));
    let r2, e2 = oauth::validate_id_token(c, hc, t.id_token, ar.nonce, "another access token");
    print("  with another access token: ", oauth::error_text(e2));
    c.client_id.clear();
    c.client_id.append("other-app");
    let r3, e3 = oauth::validate_id_token(c, hc, t.id_token, ar.nonce, t.access_token);
    print("  at another client: ", oauth::error_text(e3));
    c.client_id.clear();
    c.client_id.append("native-app");
    c.now = NOW + 3600;
    let r4, e4 = oauth::validate_id_token(c, hc, t.id_token, ar.nonce, t.access_token);
    print("  an hour later: ", oauth::error_text(e4));
}
