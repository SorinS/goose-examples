// SSPI: Windows' own security packages, from Goose.
//
// On Windows, Kerberos, NTLM, Negotiate (which picks one of them) and
// Schannel (TLS) live behind one API, SSPI, and use the logged-in user's
// credentials without asking for a password: that is single sign-on.
// gslib's `sspi` calls it through `extern "lib"` declarations, with no C of
// its own. This program lists the packages, then makes the first token a
// browser would send to an intranet site (HTTP Negotiate, RFC 4559: the
// "Authorization: Negotiate ..." header), without connecting to it.
// `sspi::available()` is false elsewhere, and the program says so. (With
// this goose, a program calling sspi on macOS stops at start with "cannot
// load kernel32", before main runs: hence build-only.)
//
//   goose build 08-gslib-tour/73_sspi.goose
//   73_sspi.exe [intranet.example.com]
//
// test: build
import std;
import os;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import gslib.sspi;
import gslib.sspi.negotiate;

fn main() {
    guard sspi::available() else { print("SSPI is Windows'; nothing to do here"); return; }
    let list, st = sspi::packages();
    guard st == sspi::OK else { print("packages: ", sspi::error_text(st)); exit(1); }
    for p in list { print(p.name, "  max token ", p.max_token, "  ", p.comment); }

    let argv = args();
    if argv.len < 2 { return; }
    // The logged-in user's credentials (no user, no password), for HTTP/host.
    var a, sa = sspi::http_negotiate(argv[1], sspi::NEGOTIATE, "", "");
    guard sa == sspi::OK else { print("negotiate: ", sspi::error_text(sa)); exit(1); }
    let first, s1 = sspi::http_authorization(a, "");
    if s1 < 0 { print("first token: ", sspi::error_text(s1)); }
    else { print("Authorization: ", first[..min(first.len, 60)], "... (", first.len, " characters)"); }
    sspi::http_close(a);
}
