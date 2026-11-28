// A module for 10_modules.goose with no namespace: its declarations go
// into the global namespace of whoever imports it.

import std;

fn shout(s: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    out.append(s);
    to_upper(out);
    out.push('!');
    return out;
}
