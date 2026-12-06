# Goose examples

Small, runnable programs for learning [Goose](https://github.com/aardappel/goose),
in reading order. Each one teaches one thing, says so in its header
comment, and prints something you can check. The first seven chapters use
only the language and its standard library; chapters 8 and 9 use
[gslib](https://github.com/SorinS/gslib), the library collection
(cryptography, X.509, TLS, HTTP, YAML, XML, compression, JOSE, OpenPGP,
Kerberos, NTLM, RADIUS, SMB, WebAuthn and more) that fills in what the
standard library leaves out, with the package it is built on,
[goose-crypto](https://github.com/SorinS/goose-crypto), which holds the
cryptography (bignum, ASN.1, X.509, TLS and SSH); chapter 10 is
functional programming with `fun` (Option, Result, Either and pipes), a
package of its own carried in the chapter.

Every example is a complete program with a `fn main`. Most run offline; the
few that need the network, Windows or hardware say so in their header, and
the tests only build them.

## Running the examples

You need the `goose` compiler on your `PATH` (or point `GOOSE` at it).

```bash
goose run 01-basics/01_hello.goose          # compile in-process and run
goose run 06-stdlib-and-os/02_args_and_env.goose -- --name=you   # arguments after --
goose build -o build/hello 01-basics/01_hello.goose && ./build/hello   # a native executable
goose check 02-memory-model/06_shrink_rules.goose   # typecheck only
```

`goose run` uses the TinyCC backend built into the compiler, so the
examples in chapters 1 to 5 need nothing else installed. Without `-o`,
`goose build` puts the executable beside the source. `goose build` compiles the generated C with the C
compiler it finds (`goose toolchain` shows which). The examples in
`05-concurrency/` need `goose build`: threads cannot run in-process.

To build all of them at once, into `build/<chapter>/<name>`:

```bash
make build
```

### gslib

The gslib examples (chapters 7 to 9) declare the package the way any
program would, from GitHub, pinned to a release tag:

```goose
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import crypto.bignum;
```

gslib is built on goose-crypto, the package with the cryptography
(bignum, asn1, x509, tls and ssh), and names it in its own
entry file. A root file that declares gslib therefore declares crypto
too, from exactly that source (another source is a compile error, and
leaving it out is an error that names the line to add), and imports
those modules from it: `crypto.bignum`, `crypto.x509`, `crypto.tls`.

The compiler fetches both once into `~/.goose/pkg` (`goose fetch file.goose`
does that ahead of time, for working offline). To move to a newer gslib,
change the tag, and crypto's too if the new gslib names a newer
goose-crypto. A commit can be pinned too, by its full hash: the fetch
asks GitHub for exactly that ref, and an abbreviated hash is not found.
To use a gslib checkout on disk instead, use a path source, relative to
the file that declares it:

```goose
import gslib from "../../gslib.git";
import crypto from "SorinS/goose-crypto@v0.9.8";
```

crypto keeps the GitHub source gslib names, even then.

gslib's C parts (its sockets, for one) are compiled with the system C
compiler the first time a program needs them, under `goose run` too, so
the gslib examples need a C compiler where the others do not.

### Tests

```bash
make test        # every example, compared with its expected output
make check       # goose format --check, then goose check on every example
make format      # goose format everything
make test GSLIB=../gslib.git    # the gslib examples against a local checkout
```

`scripts/run_all.py` (behind `make test`) runs each offline example four
ways: `goose run` at `-O0`, `-O2` and `--debug`, then a native
`goose build` into `build/` and the resulting binary. Each run's output must
match `<chapter>/expected/<name>.txt`. Threaded examples are built and run
natively only. Network examples are type-checked and built, never run, and
so are build-only ones: Windows-only programs, system services and
hardware this machine may not have. A `// test:` line in an example's
header says which kind it is. Each run gets
a fresh working directory under `build/run/`, so examples that write files
never write into the source tree. `--only TEXT` runs a subset, `-j N` sets
the parallelism (4 by default), and `--update` rewrites the expected
outputs after a change you have checked by eye. `--gslib DIR` (what
`GSLIB=` passes) tests the gslib examples against a local checkout: each
chapter is copied to `build/src/` with the `import gslib from` line
rewritten to a path source for DIR, and the copies are built and run.

## Chapters

### [01-basics](01-basics/)

- `01_hello.goose`: `fn main`, `print`, and run, build and check.
- `02_values.goose`: `let`/`var`/`const`, literals that adapt to their type, arithmetic at the operands' width, `as` and `as!`, Euclidean `%`, wrapping unsigned math.
- `03_control_flow.goose`: `if` and `match` as expressions, the loop forms, `guard`, `block` with `break` values, `defer`.
- `04_functions.goose`: several results, the trailing-bool idiom, defaults, UFCS (`x.f(a)` is `f(x, a)`), reference parameters, nested functions.
- `05_strings.goose`: builders, finished strings, inline strings and views; `format`, `str`, `split`, `trim`, `parse_int`, `format_int`; raw `"""` strings.
- `06_arrays.goose`: `T[k]`, `T[]`, `T[..k]`, `T[..]`, `T[>..]`, `T[>..<]` and slices `T[:]`, and which to use when.
- `07_structs.goose`: literals, field defaults and `..`, `let` fields, a `format` overload, memberwise arithmetic, generic structs.
- `08_enums.goose`: variants, exhaustive `match`, case functions, and fixed versus variable storage modes.
- `09_references.goose`: transparent `T&` references, `.=` and `.==`, optionals `T?` narrowed by `if`, `while` and `guard`.
- `10_modules.goose` (with `lib/`): `import`, `namespace`, and how UFCS and `format` find a type's namespace.

### [02-memory-model](02-memory-model/)

The rules that surprise newcomers. Each file compiles; the code that would
break a rule is shown commented out, with the compiler's actual error.

- `01_data_stacks.goose`: no heap; scope exit frees; growable arrays never move, so references survive growth.
- `02_no_implicit_copies.goose`: non-fixed values bind by reference; `copy(x)` is the visible O(n) copy; results are moved, not copied.
- `03_one_resizable_per_struct.goose`: one resizable field per ordinary struct, and it goes last; no arrays of growable arrays.
- `04_root_structs.goose`: `root struct` owns several growable fields; owners are never copied, returned or nested.
- `05_const_ref_params.goose`: why a temporary cannot bind to a `const T&` parameter, and the three ways around it.
- `06_shrink_rules.goose`: when `clear`/`pop` are allowed (liveness, not scope), holders, and grow-shrink arrays.
- `07_lifetimes.goose`: roots instead of lifetime annotations; returning slices of arguments; no aliasing rules.
- `08_construction_in_place.goose`: results are built where they land; why nothing may grow an array while an element is being built in it.
- `09_sequential_arrays.goose`: variable-size elements are packed and walkable but not indexable; an index of references fixes that.
- `10_pools.goose`: `slot_pool<T>` for lifetimes that do not nest.

### [03-functions-and-generics](03-functions-and-generics/)

- `01_generics.goose`: untyped and `<T>` parameters, explicit type arguments, errors reported per instantiation.
- `02_blocks_and_hofs.goose`: function parameters, trailing blocks, `map`/`filter`/`fold`/`sort`, and `return` from inside a block.
- `03_no_stored_functions.goose`: why function values cannot be stored, and the enum-plus-case-functions idiom instead.
- `04_recursion.goose`: `recursive fn`, a tree in one array, and the no-growable-locals-across-the-call rule.
- `05_overloading.goose`: overload ranking, a generic fallback, `format` overloads, and ambiguity errors.
- `06_const_for.goose`: compile-time reflection over fields, variants and types with `const for` and `const if`.

### [04-errors-and-testing](04-errors-and-testing/)

- `01_result_pairs.goose`: a value plus a trailing `bool`, and `T?` for "found or not".
- `02_error_codes.goose`: named error-code constants matched by name, as gslib does.
- `03_return_from.goose`: `return E from f` for errors deep inside a parser.
- `04_exceptions.goose`: the standard `exception` module: `try`, `throw`, a struct error type, `finally`.
- `05_assert_abort_exit.goose`: `assert`, `abort`, `exit`, and what runtime failures look like (ends with status 3 on purpose).
- `06_self_checking_test.goose`: a test program in gslib's style: a failure counter, known-answer tables, exit status 1 on failure.
- `07_expected_output.goose`: deterministic output as the test, and how this repository's runner uses it.

### [05-concurrency](05-concurrency/)

All of these need `goose build` (threads do not run in-process).

- `01_spawn_and_wait.goose`: `thread_fn`, `thread_spawn` with arguments, `thread_wait`.
- `02_worker_pool.goose`: typed queues (`qput`, `qget<T>`), stop jobs, `hardware_threads()`.
- `03_shared_nothing.goose`: each worker has its own copy of the globals; only flat values cross.
- `04_contained_workers.goose`: `thread_spawn_contained` turns a worker's crash into a failed wait.
- `05_flat_messages.goose`: messages with variable-size data inside, and `qlimit`.

### [06-stdlib-and-os](06-stdlib-and-os/)

- `01_files.goose`: `read_file`, `write_file`, `append_file`, `write_file_atomic`, `list_dir` and friends.
- `02_args_and_env.goose`: `args()`, a small flag parser, `env`, `exit` codes.
- `03_time.goose`: `time()`, `clock()`, `clock_ns()`, `sleep_ms` (output varies, so it is not compared).
- `04_random.goose`: the seeded `rng`, `shuffle`, and why `os::random_seed()` is not for keys.
- `05_embed_file.goose`: `embed_file` puts a data file into the executable at compile time.
- `06_extern_c.goose`: `extern fn` to libm and libc, and which types can cross to C.
- `07_own_c.goose` (with `07_own_c.build` and `c/checksum.h`): a program's own C through a build sidecar: slices, structs and builders.
- `08_dictionary.goose`: `dictionary<K, V>`: insert, get, update, remove, each; struct keys with a `hash` overload.
- `09_regex.goose`: the `regex` module: captures, counting, replacing with a block, error reporting.
- `10_serialize.goose`: `to_bytes`/`from_bytes` for a linked tree, and the verifier rejecting a tampered image.

### [07-packages](07-packages/)

- `01_local_package.goose` (with `pkgs/mathx/`): a package of your own, declared by path, with a second module imported by name.
- `02_using_gslib.goose`: declaring gslib and the goose-crypto it is built on, importing just the modules you need, and the git form for your own programs.

### [08-gslib-tour](08-gslib-tour/)

One small program per area of gslib, every library in it at least once.
Most run offline and print the same every time, checked against the
published test vectors where there are some; the network protocols are
shown without a network, both ends in one program or their messages
built and read. Those marked *network* need the network and those
marked *build* need Windows, a service manager or hardware; the tests
only build them.

- `01_hashing_hmac.goose`: SHA-256, SHA3 and BLAKE2b known answers, streaming SHA-256, HMAC (RFC 4231), constant-time tag comparison.
- `02_aes_gcm.goose`: AES-256-GCM seal and open; a flipped ciphertext bit or a changed header is refused.
- `03_chacha20_poly1305.goose`: ChaCha20-Poly1305 with a record counter as the nonce.
- `04_ed25519.goose`: Ed25519 sign and verify, what makes verification fail, deterministic signatures.
- `05_ecdsa_p256.goose`: ECDSA on P-256 and P-384, DER signatures, ECDH on the same keys.
- `06_x25519.goose`: X25519 key agreement, a low-order peer key rejected, HKDF to derive keys.
- `07_rsa.goose`: RSA-2048: PSS and PKCS #1 v1.5 signatures, OAEP encryption.
- `08_base64_hex.goose`: gslib's `hex` (lower and upper case, constant time, strict decoding, a `hexdump -C` dump), base64, base64url and PEM; bad input comes back as `false`.
- `09_parse_certificate.goose`: an embedded test chain: PEM to DER to a parsed certificate, its names, dates, SANs and fingerprint.
- `10_verify_chain.goose`: a private CA made in the program, then chain verification passing and failing (wrong host, missing intermediate, expired, impostor root).
- `11_tls_client.goose`: *network*: a TLS 1.3 HTTPS GET of example.com, with the program moving the bytes.
- `12_http_server.goose`: *network*: a tiny HTTP/1.1 server on 127.0.0.1:8080.
- `13_json.goose`: the standard `json` module: read into your own structs, write back, report errors with their position.
- `14_yaml.goose`: decode a YAML configuration into structs, with per-field errors.
- `15_xml.goose`: parse an Atom feed, walk elements, attributes and text; XXE refused.
- `16_cbor.goose`: deterministic CBOR, strict decoding, diagnostic notation.
- `17_gzip.goose`: gzip round trip, corruption detected, a decompression bomb capped.
- `18_zip.goose`: build a zip in memory, list it, extract a file.
- `19_dns_query.goose`: *network*: A and AAAA lookups for example.com.
- `20_jwt.goose`: HS256 and EdDSA JWTs, verified on a fixed clock; expired, wrong-audience and wrong-key tokens refused.
- `21_openpgp.goose`: make an Ed25519 OpenPGP key, cleartext-sign, verify with the public key only.
- `22_mime_multipart.goose`: write a multipart/form-data upload, then parse it back in pieces.
- `23_radius.goose`: a RADIUS Access-Request and Access-Accept with the password hidden and Message-Authenticator first; a changed byte, a wrong secret and a stray answer refused.
- `24_ntlm.goose`: an NTLMv2 logon in one program, with MIC and channel bindings, then sealed messages; a replay, a wrong password and NTLMv1 refused.
- `25_kerberos_keys.goose`: Kerberos keys from a password for every encryption type (RFC 3962's vector checked), encryption with key usages, checksums, the PRF and KRB-FX-CF2.
- `26_smb_keys.goose`: SMB 3.1.1's keys from Microsoft's published test vector, a WRITE encrypted with AES-128-GCM into the bytes Windows sent, and AES-GMAC signing.
- `27_webauthn.goose`: a WebAuthn registration and sign-in with a software authenticator; a replay refused (output varies: random challenges).
- `28_signer.goose`: a key held elsewhere (a token) signs a certificate through a signer block, gslib never seeing the private key.
- `29_key_derivation.goose`: HKDF, PBKDF2, scrypt and Argon2id, each against its RFC's test vector.
- `30_aes_modes.goose`: AES-CBC and AES-CTR (SP 800-38A) and what a flipped bit does to them, CMAC (RFC 4493), and CCM refusing the same flip.
- `31_key_wrap.goose`: AES Key Wrap (RFC 3394) and with padding (RFC 5649); a tampered wrap and a wrong KEK refused.
- `32_ed448_x448.goose`: Ed448 signatures with and without a context, and X448 key agreement, on RFC 8032's and RFC 7748's vectors.
- `33_more_curves.goose`: deterministic ECDSA and ECDH on P-521 and brainpoolP256r1 (RFC 7027), a point from the wrong curve refused.
- `34_ml_kem.goose`: post-quantum ML-KEM-768 (FIPS 203): sizes, a key from a seed matching OpenSSL's, implicit rejection of a changed ciphertext.
- `35_ml_dsa.goose`: post-quantum signatures: ML-DSA-65 (FIPS 204) matching OpenSSL's, hedged signing and contexts; SLH-DSA (FIPS 205).
- `36_hpke.goose`: HPKE (RFC 9180): its A.1 test vector sealed in order and exported, then a single shot to an X-Wing (ML-KEM-768 + X25519) key.
- `37_nacl.goose`: NaCl's secretbox, box and sealed box against Go's x/crypto outputs; tampering and the wrong recipient refused.
- `38_big_integers.goose`: arbitrary-size integers: 2^127 - 1, floor and truncating division, 50!, Miller-Rabin on Mersenne numbers, a toy RSA.
- `39_random_bytes.goose`: `os::random_bytes`, where every key and nonce comes from; checking random output without printing it, and why std's seeded `rng` must never make keys.
- `40_asn1_der.goose`: a DER record written and read field by field; trailing bytes, a cut end and a non-minimal length refused (and that last one read as BER).
- `41_compress_formats.goose`: raw DEFLATE, zlib, bzip2 and xz round trips, CRC-32, Adler-32 and CRC-64 check values, each kind of corruption caught.
- `42_tar.goose`: a tar archive built in memory with fixed times, listed like `tar tvf`, a file extracted, a `../` path refused.
- `43_mime_encodings.goose`: quoted-printable, RFC 2047 encoded-words both ways, media types with RFC 2231 parameters, types by file extension.
- `44_regex.goose`: gslib's regex: captures, `\A`/`\z` for validation, `$` and a final newline, `\b`/`\B`, the `m` flag, a compile error.
- `45_csr_crl.goose`: a CSR made and checked, a certificate issued from it, then revoked: its status from two CRLs and an expired one.
- `46_pkcs12.goose`: a key and its certificate in a password-protected PKCS #12 file and back; a wrong password and a changed byte refused.
- `47_cms_signed.goose`: CMS SignedData, attached and detached, with Ed25519 and ML-DSA-65 signers; changed content and an untrusted CA refused.
- `48_ocsp.goose`: an OCSP request and the answers of a local responder: good, revoked, stale, a delegated responder, and two impostors.
- `49_xml_signature.goose`: canonical XML, an enveloped Ed25519 XML Signature, a changed total and a signature-wrapping attack refused.
- `50_timestamp.goose`: an RFC 3161 time-stamp from a local TSA on a fixed clock: imprint, nonce, policy and genTime checked; another document refused.
- `51_tls_in_memory.goose`: a TLS 1.3 client and server in one process, with the post-quantum X25519MLKEM768 group and with X25519; a wrong host name refused.
- `52_ssh.goose`: an OpenSSH key, its fingerprint as ssh-keygen prints it and a signature as Go makes it; then an SSH login and command in memory.
- `53_http_messages.goose`: URLs parsed and resolved, an HTTP/1.1 request written and parsed (header injection and request smuggling refused), HPACK on RFC 7541's examples.
- `56_ldap.goose`: LDAP distinguished names, filters to BER and back, a filter-injection attempt escaped, a SearchRequest as go-ldap writes it.
- `57_dns_offline.goose`: DNS messages packed and printed as dig does, a zone file read, and DNSSEC signing and DS records on RFC 8080's Ed25519 example.
- `58_jwe_jwk.goose`: JWK thumbprints (RFC 7638, RFC 8037), RFC 7520's encrypted token opened, ECDH-ES to an X25519 key; wrong keys refused.
- `59_kerberos_messages.goose`: a keytab from a password, byte for byte as MIT's ktutil writes it, and an AS-REQ as MIT encodes it.
- `60_mail_dkim.goose`: a MIME message with text, HTML and an attachment, DKIM-signed with RFC 8463's Ed25519 key; a changed body fails.
- `61_openpgp_encrypt.goose`: OpenPGP encryption to RFC 9580's v6 key and to a passphrase (gpg's message too), and to a post-quantum ML-KEM + X25519 key.
- `62_acme.goose`: what an ACME client computes: the account key's thumbprint, http-01 and dns-01 answers, a signed request (RFC 8037's vector).
- `63_oauth.goose`: an OpenID Connect login offline: PKCE (RFC 7636), the authorization URL, the callback, the ID token checked on a fixed clock.
- `64_saml.goose`: a SAML identity provider and service provider in one program; a changed attribute, a wrapped assertion and an old one refused.
- `65_est.goose`: an EST enrollment against a test CA in memory: 401 without credentials, 202 held for approval, then the certificate.
- `66_scep.goose`: a SCEP enrollment against a test CA in memory; a wrong challenge password refused.
- `67_kmip.goose`: a KMIP request's TTLV bytes read apart, then a key's life with an in-memory key manager: create, activate, encrypt, revoke, destroy.
- `68_net_addresses.goose`: IP addresses printed the RFC 5952 way, classified, matched against prefixes; host:port; Punycode host names.
- `69_tpm2_policy.goose`: TPM 2.0 policy digests (the TCG EK policy, PCR and PIN, PolicyOR) and a recorded swtpm quote verified, with no TPM.
- `70_pkcs11_templates.goose`: PKCS #11 key templates, mechanisms and return codes by name, as a program hands them to an HSM.
- `71_sys_info.goose`: `sys`: the host, processes, users, file stat and locks, signals as values; prints only facts that hold everywhere.
- `72_service.goose`: *build*: one program as a Windows service, systemd unit or launchd agent, with install, start, stop and status verbs.
- `73_sspi.goose`: *build*: Windows' SSPI: the security packages and a first Negotiate token, from the Windows login.
- `74_hex.goose`: `hex::encode` and `hex::decode`: lowercase out, either case in, appending to a builder; bad input refused with the builder left as it was.
- `75_hexdump.goose`: a `hexdump -C` of a file, or of a few bytes of its own, with `hex::dump`.
- `76_hex_digest_and_key.goose`: a SHA-256 digest shown as hex and checked against FIPS 180-2's; a key read from hex text; a digit missing refused.

### [09-projects](09-projects/)

Larger programs that combine the chapters. Each runs a self-test on
canned input when started with no arguments (that is what the tests run),
and does the real thing when given arguments.

- `01_file_server.goose`: a static file server on gslib's HTTP/1.1 server, with a path-traversal guard; `serve DIR PORT` listens on 127.0.0.1.
- `02_jwt_api.goose`: a JSON API whose login checks a bcrypt password and issues an HS256 JWT that the protected routes verify.
- `03_password_cli.goose`: `hash` and `verify` with Argon2id (PHC strings) and bcrypt, checked against published test vectors.
- `04_log_parser.goose`: an access-log report: counts per status and path, top N, with no text copied.
- `05_kv_store.goose`: a key-value store with an append-only log, snapshots by `to_bytes` and `write_file_atomic`, and a checksum.

The servers in 01 and 02 use a short POSIX socket shim (`09-projects/web/socket.c`),
so they build on macOS and Linux.

### [10-functional](10-functional/)

Functional data types with `fun`, the fungoose package, carried in
`10-functional/pkgs/fun/` and declared by path (`import fun from
"./pkgs/fun";`). The chapter's [README](10-functional/README.md) is the
package's: how Goose's generic enums, `match` and inlined function values
make these types, the two modes (fixed and variable), and what Goose
cannot express. The package's own tests are in `10-functional/tests/`
and run with the examples.

- `01_option.goose`: a value that may not be there: `some`, `none`, `or_else`, `map`, `flat_map`, `match_with`.
- `02_result.goose`: errors as values: chaining with `flat_map`, `map_err`, `try` from a Go-style pair, `do` catching a throw.
- `03_either.goose`: one of two meaningful types: `left`, `right`, `swap`, `match_with`, `for_each`.
- `04_pipes.goose`: `pipe2` to `pipe4` over plain values and Options, and a nested function as a step.
- `05_config.goose`: Option, Result and Either together: ports read from config lines.

## Goose for Go, Rust and C programmers

The syntax will look familiar. These are the things that surprise people,
roughly in the order you will hit them.

**There is no heap.** No `malloc`/`free`, no garbage collector, no
reference counting, no destructors. Every string or growable array is
owned by a variable and freed, all at once, when that variable's scope
ends. A growable array never moves when it grows, so a reference into it
stays valid after any number of pushes, which a C++ `vector`, a Rust `Vec`
or a Go slice cannot promise. Returning a built-up value costs nothing:
it is constructed directly in the caller's variable.

**Copies are explicit.** Plain structs and scalars copy on assignment as in
C. Anything of variable size (strings, arrays) never copies silently: `let
b = a;` makes `b` another name for `a`, and `copy(a)` is how you ask for
an O(n) copy. Passing an array to a function passes it by reference.

**There is no string type.** A string is an array of bytes, and the array
type says what you can do with it: `u8[>..]` is a builder, `u8[]` a
finished string, `u8[..16]` a small string stored inline in a struct, and
`u8[:]` a view. A string literal is a `const u8[:]`. `split` returns views
into its input, not new strings.

**Several array types.** Instead of one `Vec`/`vector`/slice, Goose has a
family that differs in what the size may do: fixed `T[k]`, frozen `T[]`,
limited `T[..k]`, grow-only `T[>..]`, grow-shrink `T[>..<]`, and the view
`T[:]`. Arrays of variable-size elements are packed and can be iterated
but not indexed.

**Structs hold at most one growable array, as the last field.** For a
type owning several growable arrays, use a `root struct`, which lives only
in a variable and is passed by reference. You cannot have an array of
growable arrays either: inner arrays are frozen (`T[]`) or limited
(`T[..k]`).

**No lifetime annotations, and no aliasing rules.** Every reference has an
inferred *root*, the variable that owns its target, and must not outlive
it. Two mutable references to one thing are fine (there is no shared
memory between threads to race on). What you will meet instead is the
shrink check: you cannot `clear` or `pop` an array while a slice into it
is still used later.

**Temporaries do not bind to references.** Unlike C++'s `const T&`, a
literal or a call result cannot be passed to a `T&` or `const T&`
parameter: it has no variable to be rooted at. Pass small structs by value,
take arrays as slices (`const T[:]`, which accept temporaries), or bind
the temporary to a `let` first.

**Methods are free functions.** There are no classes, `impl` blocks or
traits. `x.f(a)` is just `f(x, a)`. Generic code is checked per
instantiation, so there are no trait bounds or interfaces to declare.
Polymorphism is `enum` plus `match`, or one overload per variant.

**Functions are not values you can keep.** You can pass a function, or a
trailing block `{ it * 2 }`, down to a generic function, but never store
it in a variable, field or array, or return it. There are no closures that
escape and no function pointers. Stored behaviour becomes an enum tag.

**Recursion is opt-in.** A recursive cycle starts with `recursive fn`, and
no function in it may hold a growable local across the recursive call.
State that the recursion grows is owned by a non-recursive caller and
passed in.

**Errors are values.** No exceptions and no `Result`: return a value and a
trailing `bool`, or a `T?` (a nullable reference), or an error code. For
errors deep in a call tree, `return E from f` jumps out to the innermost
call of `f`, checked at compile time; the `exception` module wraps this
as `try`/`throw`.

**Integers do exactly what their types say.** Arithmetic happens at the
operands' width (no promotion to `int`), mixing `u32` and `i32` is an
error rather than a silent conversion, unsigned math wraps, `%` is
Euclidean (never negative), and narrowing needs `as` (checked under
`--debug`) or `as!` (never checked). Even `2.75 as i64` aborts under
`--debug`, because it changes the value; truncate with `as!`.

**Threads share nothing.** A `thread_fn` worker gets its own copy of the
globals, and data crosses between threads only through typed queues, as
flat values (no references inside). There are no locks or atomics. Threads
need a native build.

**The whole program is compiled at once**, to C, and recompiling is fast
enough that `goose run` is the normal way to try something.

For more, see the Goose docs: `docs/tutorial.md`, `docs/reference.md`,
`docs/stdlib.md`, and "Goose for C++ and Rust Programmers" in the compiler's
repository.

## License

Apache License 2.0, the same as gslib; see [LICENSE](LICENSE).
