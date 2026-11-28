/* The C half of 07_own_c.goose, included into the program's generated C
   (the sidecar 07_own_c.build lists it under c_headers). Being included
   after Goose's own type declarations, it can use them: sl_u8 is the
   slice type of u8[:] ({ data, len }), Stats_g is the Goose struct Stats
   (every program-defined name gets a _g suffix, fields too), and
   gs_rref/gs_bld_append append to a Goose u8[>..] builder.
   static inline keeps it header-only, so it builds under the in-process
   TinyCC of `goose run` as well as under `goose build`. */
#ifndef GOOSE_EXAMPLES_CHECKSUM_H
#define GOOSE_EXAMPLES_CHECKSUM_H
#include <string.h>

/* Adler-32 of a byte slice. */
static inline uint32_t adler32(sl_u8 s) {
    uint32_t a = 1, b = 0;
    for (int64_t i = 0; i < s.len; i++) {
        a = (a + s.data[i]) % 65521u;
        b = (b + a) % 65521u;
    }
    return (b << 16) | a;
}

/* Fills a Goose struct through a pointer. */
static inline void byte_stats(sl_u8 s, Stats_g *out) {
    out->min_g = 255;
    out->max_g = 0;
    out->count_g = s.len;
    for (int64_t i = 0; i < s.len; i++) {
        if (s.data[i] < out->min_g) out->min_g = s.data[i];
        if (s.data[i] > out->max_g) out->max_g = s.data[i];
    }
}

/* Appends to a Goose string builder: how C hands bytes back. */
static inline void c_banner(gs_rref out) {
    const char *s = "made in C";
    gs_bld_append(out, s, strlen(s));
}
#endif
