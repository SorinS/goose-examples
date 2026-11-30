# Preview: std's `hex` module

Programs for the `hex` module that goose's standard library gains with the
stdlib-hex patch: bytes as hex text and back (`encode`, `encode_upper`,
`encode_ct`, `to_str`, `decode`, `value`) and `hexdump -C`'s layout
(`dump`). The module is not in a goose release yet, so these live outside
the numbered chapters: `make test`, `make build` and `make check` leave
them alone, and the repository still builds with a released goose.

Run them with a goose built with the patch:

```bash
G=~/Dev/Goose/goose-hex/build/goose
$G run preview/hex/01_encode_decode.goose      # encode, decode, refusals, value
$G run preview/hex/02_hexdump.goose            # a dump of a few bytes
$G run preview/hex/02_hexdump.goose -- /bin/ls # or of a file
$G run preview/hex/03_digest_and_key.goose     # SHA-256 via gslib, a key in constant time
```

`03_digest_and_key.goose` declares gslib from GitHub (`SorinS/gslib@v0.9.6`, with
`SorinS/goose-crypto@v0.9.5` beside it), as chapter 8 does.

When goose ships the module, these move into `06-stdlib-and-os/`, with
expected outputs.
