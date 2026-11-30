// Big integers: bignum's BigInt, from parsing and 50! to a Miller-Rabin
// test and a toy RSA done by hand with modpow and modinv.
//
// Public-key cryptography is arithmetic on numbers hundreds of digits
// long, and `bignum::BigInt` is goose-crypto's integer of any size. Goose
// has no operator overloading, so arithmetic is named functions (`add`,
// `mul`, `divmod`, `modpow`), and `==` does not apply: compare with `eq` or
// `cmp`. A result is built in place where it is stored, so `x = add(x, y)`
// would overwrite its own input and does not compile; write `add_to(x, y)`
// or `let t = add(x, y); x = copy(t);`. BigInt takes time that depends on
// the values, so it is for public numbers and exercises like these;
// goose-crypto's RSA and curves do their secret work in constant time with
// other code. The RSA here has no padding and tiny primes: it shows the
// mathematics only.
//
//   goose run 08-gslib-tour/38_big_integers.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import crypto.bignum;

fn mersenne(p: i64) -> bignum::BigInt { bignum::sub(bignum::pow(bignum::big(2), p as u64), bignum::one()) }

// Miller-Rabin with twelve fixed bases: false means certainly composite,
// true means prime (proven for n below 3 * 10^24, very likely above).
fn probably_prime(n: const bignum::BigInt&) -> bool {
    if bignum::cmp_i64(n, 2) < 0 { return false; }
    if bignum::is_even(n) { return bignum::cmp_i64(n, 2) == 0; }
    let n1 = bignum::sub(n, bignum::one());
    var d = copy(n1);                           // n - 1 = d * 2^s, d odd
    var s = 0;
    while bignum::is_even(d) { let t = bignum::shr(d, 1); d = copy(t); s++; }
    for a in [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37] {
        if bignum::cmp_i64(n1, a) <= 0 { continue; }
        var x = bignum::modpow(bignum::big(a), d, n);
        if bignum::cmp_i64(x, 1) == 0 || bignum::eq(x, n1) { continue; }
        var composite = true;
        for i in 1..s {
            let y = bignum::mod_floor(bignum::sqr(x), n);
            x = copy(y);
            if bignum::eq(x, n1) { composite = false; break; }
        }
        if composite { return false; }
    }
    return true;
}

fn main() {
    // Text in and out, in any base from 2 to 36.
    let m127 = mersenne(127);
    let parsed, ok = bignum::parse("170141183460469231731687303715884105727");
    print("2^127 - 1 = ", m127, " = 0x", bignum::to_hex(m127), " (", bignum::bit_len(m127), " bits)");
    print("  parsed from decimal and equal: ", ok && bignum::eq(parsed, m127));
    let bad, okbad = bignum::parse("12x4");
    print("  \"12x4\" parsed: ", okbad);

    // Division of negatives: truncating like C, or floor like Python.
    let q1, r1 = bignum::divmod(bignum::big(-17), bignum::big(5));
    let q2, r2 = bignum::divmod_floor(bignum::big(-17), bignum::big(5));
    print("-17 / 5: truncating ", q1, " rem ", r1, ", floor ", q2, " mod ", r2);

    // 50!, multiplied in place.
    var f = bignum::one();
    for i in 1..51 { bignum::mul_to(f, bignum::big(i)); }
    let text = bignum::to_str(f);
    var zeros = 0;
    while text[text.len - 1 - zeros] == '0' { zeros++; }
    print("50! = ", text);
    print("  ", text.len, " digits, ", zeros, " trailing zeros (50/5 + 50/25 = 12)");
    let small, fits = bignum::to_i64(f);
    print("  fits an i64: ", fits);

    // Mersenne numbers 2^p - 1: prime for p = 61 and 89, not for 67,
    // whose factors Frank Cole found by hand in 1903.
    let p = mersenne(61);
    let q = mersenne(89);
    let m67 = mersenne(67);
    print("Miller-Rabin: 2^61 - 1 ", probably_prime(p), ", 2^89 - 1 ", probably_prime(q), ", 2^67 - 1 ",
          probably_prime(m67));
    print("  2^67 - 1 = 193707721 * 761838257287: ",
          bignum::eq(bignum::mul(bignum::big(193707721), bignum::big(761838257287)), m67));

    // Toy RSA from those two primes: n = pq, d = 1/e mod (p - 1)(q - 1).
    let n = bignum::mul(p, q);
    let phi = bignum::mul(bignum::sub(p, bignum::one()), bignum::sub(q, bignum::one()));
    let e = bignum::big(65537);
    let d, inv = bignum::modinv(e, phi);
    print("RSA: n = ", n, " (", bignum::bit_len(n), " bits)");
    print("  gcd(e, phi) = ", bignum::gcd(e, phi), ", d = ", d, " (", inv, ")");
    let m = bignum::from_bytes_be("hello!");
    let c = bignum::modpow(m, e, n);
    let back = bignum::modpow(c, d, n);
    print("  \"hello!\" = ", m, " -> ", c, " -> \"", bignum::to_bytes_be(back, 6), "\"");
}
