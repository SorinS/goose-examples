// Error codes: named constants, matched by name.
//
// Teaches: when callers need to tell failures apart, return an error
// code: 0 for success and named negative constants for each failure, as
// gslib does (compress::ERR_FORMAT, ERR_CHECKSUM, ...). Named constants
// can be used in `match` arms, so the handling reads like an enum, and a
// code travels through any number of plain functions unchanged.
//
//   goose run 04-errors-and-testing/02_error_codes.goose

let OK = 0;
let ERR_EMPTY = -1;
let ERR_TOO_LONG = -2;
let ERR_BAD_CHAR = -3;

fn error_text(e: i64) -> const u8[:] {
    match e {
        OK => "ok",
        ERR_EMPTY => "empty",
        ERR_TOO_LONG => "too long",
        ERR_BAD_CHAR => "bad character",
        _ => "unknown error",
    }
}

// Validates a username; on success also returns its normalized form.
fn check_username(s: const u8[:], out: u8[>..]&) -> i64 {
    if s.len == 0 { return ERR_EMPTY; }
    if s.len > 12 { return ERR_TOO_LONG; }
    for c in s {
        let lower = if c >= 'A' && c <= 'Z' { c + 32 } else { c };
        let fine = (lower >= 'a' && lower <= 'z') || (lower >= '0' && lower <= '9') || lower == '_';
        if !fine { return ERR_BAD_CHAR; }
        out.push(lower);
    }
    return OK;
}

fn main() {
    for name in ["Ada_Lovelace", "", "a_very_long_username", "bad name", "goose42"] {
        var norm: u8[>..] = [];
        let e = check_username(name, norm);
        if e == OK {
            print("'", name, "' -> '", norm, "'");
        } else {
            print("'", name, "': error ", e, " (", error_text(e), ")");
        }
    }
}
