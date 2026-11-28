// A password hasher CLI: bcrypt and Argon2id from gslib, the PHC string
// format with the standard library's base64, subcommands from os::args,
// a constant-time compare, and exit codes a shell script can test.
//
//   goose build -o build/pw 09-projects/03_password_cli.goose
//   ./build/pw hash 'correct horse'                  Argon2id, as a $argon2id$... string
//   ./build/pw hash --bcrypt 'correct horse'         bcrypt, as a $2a$... string
//   ./build/pw verify '<hash>' 'correct horse'       exit status 0 if it matches, 1 if not
//   goose run 09-projects/03_password_cli.goose      no arguments: the self-test
//
// Hashes are salted with fresh random bytes, so they differ on every run;
// the self-test therefore prints whether things verify, not the hashes.
// The costs below are kept low so the self-test is quick: in production use
// bcrypt cost 10 or more, and Argon2id with at least 64 MiB of memory.

import std;
import os;
import base64;
import gslib from "SorinS/gslib@9d0d5a486819dee9a37344e5eabf9ba6f1109973";
import gslib.crypto.bignum;
import gslib.crypto.bignum.argon2;
import gslib.crypto.bignum.bcrypt;
import gslib.crypto.bignum.ct;
import gslib.entropy;

let BCRYPT_COST: i64 = 6;
let ARGON2_T:    i64 = 2;        // passes over memory
let ARGON2_M:    i64 = 1024;     // memory in KiB (1 MiB)
let ARGON2_P:    i64 = 1;        // lanes

// base64 without the '=' padding, as PHC strings write it.
fn b64_nopad(out: u8[>..]&, data: const u8[:]) {
    var t: u8[>..] = [];
    base64::encode(t, data);
    while t.len > 0 && t[t.len - 1] == '=' { t.pop(); }
    out.append(t);
}

fn b64_nopad_decode(out: u8[>..]&, text: const u8[:]) -> bool {
    var t: u8[>..] = [];
    t.append(text);
    while t.len % 4 != 0 { t.push('='); }
    return base64::decode(out, t);
}

// $argon2id$v=19$m=1024,t=2,p=1$<salt>$<hash>
fn argon2_hash(password: const u8[:]) -> u8[>..] {
    var salt: u8[16] = [0; 16];
    entropy::random_bytes(salt);
    let h = bignum::argon2id_key(password, salt, ARGON2_T, ARGON2_M, ARGON2_P, 32);
    var out: u8[>..] = [];
    format(out, "$argon2id$v=19$m=", ARGON2_M, ",t=", ARGON2_T, ",p=", ARGON2_P, "$");
    b64_nopad(out, salt);
    out.push('$');
    b64_nopad(out, h);
    return out;
}

// Reads "m=1024,t=2,p=1" into its three numbers.
fn argon2_params(s: const u8[:]) -> i64, i64, i64, bool {
    var m = 0;
    var t = 0;
    var p = 0;
    var ok = true;
    each_split(s, ',') {
        let k, v, has = split_once(it, '=');
        let n, num = parse_int(v);
        if !has || !num || n <= 0 { ok = false; }
        else if k == "m" { m = n; }
        else if k == "t" { t = n; }
        else if k == "p" { p = n; }
        else { ok = false; }
    };
    return m, t, p, ok && m > 0 && t > 0 && p > 0;
}

fn argon2_verify(phc: const u8[:], password: const u8[:]) -> bool {
    // "", "argon2id", "v=19", params, salt, hash
    let parts = split(phc, '$');
    guard parts.len == 6 && parts[1] == "argon2id" && parts[2] == "v=19" else { return false; }
    let m, t, p, ok = argon2_params(parts[3]);
    // Refuse costs an attacker could use to make us burn memory and time.
    guard ok && m <= 1 << 20 && t <= 16 && p <= 16 else { return false; }
    var salt: u8[>..] = [];
    var want: u8[>..] = [];
    guard b64_nopad_decode(salt, parts[4]) && b64_nopad_decode(want, parts[5]) && want.len >= 16 else { return false; }
    let got = bignum::argon2id_key(password, salt, t, m, p, want.len);
    // Compare in constant time: how long it takes must not say how much matched.
    return bignum::ct_eq_bytes(got, want) == 1;
}

fn bcrypt_hash(password: const u8[:]) -> u8[>..], bool {
    return bignum::bcrypt_hash(password, BCRYPT_COST);
}

// Either kind of stored hash, told apart by its prefix.
fn verify(stored: const u8[:], password: const u8[:]) -> bool {
    if starts_with(stored, "$argon2id$") { return argon2_verify(stored, password); }
    if starts_with(stored, "$2") { return bignum::bcrypt_verify(stored, password); }
    return false;
}

fn usage() {
    write_stderr("usage: 03_password_cli hash [--bcrypt] PASSWORD\n       03_password_cli verify HASH PASSWORD\n");
    exit(2);
}

fn hex(b: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    for x in b { format_uint(out, x, 16, 2, '0'); }
    return out;
}

fn self_test() {
    let pw = "correct horse battery staple";
    let a = argon2_hash(pw);
    let b, ok = bcrypt_hash(pw);
    guard ok else { abort("bcrypt_hash failed"); }
    print("argon2id string: ", split(a, '$').len - 1, " fields, starts ", a[..30]);
    print("bcrypt string:   ", b.len, " characters, cost ", bignum::bcrypt_cost(b));
    for stored in [a[..], b[..]] {
        let scheme = if starts_with(stored, "$argon2id$") { "argon2id" } else { "bcrypt  " };
        print(scheme, "  right password: ", verify(stored, pw), "  wrong password: ",
              verify(stored, "Correct horse battery staple"));
    }
    // Two hashes of one password differ (fresh salts), and both verify.
    let a2 = argon2_hash(pw);
    print("same password, different salts: hashes equal ", a == a2, ", both verify ", verify(a2, pw));
    // Damaged and foreign strings are refused, not crashed on.
    for bad in ["", "plaintext", "$argon2id$v=19$m=x,t=2,p=1$AAAA$AAAA", "$argon2id$v=19$m=1024,t=2,p=1$!!!$AAAA"] {
        print("refuses \"", bad, "\": ", !verify(bad, pw));
    }
    // Known answers, so we know the algorithms themselves are right.
    print("bcrypt known answer (OpenBSD vector): ",
          verify("$2a$05$CCCCCCCCCCCCCCCCCCCCC.E5YPO9kmyuRGyh0XouQYb4YMJKvyOeW", "U*U"));
    // RFC 9106 section 5.3: Argon2id with a secret and associated data.
    let rfc = bignum::argon2(bignum::ARGON2ID, [1; 32], [2; 16], [3; 8], [4; 12], 3, 32, 4, 32);
    print("argon2id known answer (RFC 9106): ",
          hex(rfc) == "0d640df58d78766c08c037a34a8b53c9d01ef0452d75b65eb52520e96b01e659");
}

fn main() {
    let a = args();
    if a.len == 1 { self_test(); return; }
    if a.len == 3 && a[1] == "hash" { print(argon2_hash(a[2])); return; }
    if a.len == 4 && a[1] == "hash" && a[2] == "--bcrypt" {
        let h, ok = bcrypt_hash(a[3]);
        guard ok else { write_stderr("bcrypt takes at most 72 bytes of password\n"); exit(2); }
        print(h);
        return;
    }
    if a.len == 4 && a[1] == "verify" {
        let good = verify(a[2], a[3]);
        print(if good { "ok" } else { "no match" });
        exit(if good { 0 } else { 1 });
    }
    usage();
}
