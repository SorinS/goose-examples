# Preview: std's `hex` module

Programs for the `hex` module that goose's standard library gains with
[aardappel/goose#445](https://github.com/aardappel/goose/pull/445): bytes
as hex text and back, in two functions, `encode` and `decode`. The module
is not in a goose release yet, so these live outside the numbered
chapters: `make test`, `make build` and `make check` leave them alone, and
the repository still builds with a released goose.

Run them with a goose built from that pull request's branch (`G` is its
`build/goose`):

```bash
$G run preview/hex/01_encode_decode.goose      # encode, capitals, decode, refusals
$G run preview/hex/02_hexdump.goose            # a hexdump -C of a few bytes, written over encode
$G run preview/hex/02_hexdump.goose -- /bin/ls # or of a file
$G run preview/hex/03_digest_and_key.goose     # SHA-256 via goose-crypto, a key read and shown
```

`03_digest_and_key.goose` declares gslib from GitHub (`SorinS/gslib@v0.9.8`, with
`SorinS/goose-crypto@v0.9.8` beside it), as chapter 8 does.

When goose ships the module, these move into `06-stdlib-and-os/`, with
expected outputs.
