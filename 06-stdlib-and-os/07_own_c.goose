// A program with C of its own: a .build sidecar and extern fn.
//
// Teaches: C that belongs to a program goes in a sidecar file named
// after the root file (07_own_c.build beside 07_own_c.goose). Here it
// lists a header, c/checksum.h, which is compiled together with the
// generated C, so it can use the Goose types: a slice arrives as
// { data, len }, a struct as itself, and a u8[>..]& builder as a handle
// C appends to. `goose run` and `goose build` both pick the sidecar up.
//
//   goose run 06-stdlib-and-os/07_own_c.goose

struct Stats { min: u8, max: u8, count: i64 }

extern fn adler32(s: const u8[:]) -> u32; // a slice in, a scalar out
extern fn byte_stats(s: const u8[:], out: Stats&); // a struct filled through a pointer
extern fn c_banner(out: u8[>..]&); // a builder C appends to

fn main() {
    let text = "Wikipedia";
    print("adler32(", text, ") = ", adler32(text)); // 0x11E60398 = 300286872

    var st = Stats { .. };
    byte_stats(text, st);
    print("bytes: min ", st.min, " max ", st.max, " count ", st.count);

    var banner: u8[>..] = [];
    banner.append("hello, ");
    c_banner(banner);
    print(banner);
}
