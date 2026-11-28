// Results: a value and a trailing bool, or an optional reference.
//
// Teaches: Goose has no exceptions and no Result type. For "it worked or
// it didn't", return the value and a trailing bool. For "found or not",
// return a T? that points into the input (no copy). Both are ordinary
// return values; `guard` makes the happy path read straight down.
//
//   goose run 04-errors-and-testing/01_result_pairs.goose

import std;

struct Endpoint { host: u8[..64], port: i64 }

// "host:port" -> Endpoint. The bool says whether the Endpoint means anything.
fn parse_endpoint(s: const u8[:]) -> Endpoint, bool {
    let host, port_text, has_colon = split_once(s, ':');
    guard has_colon && host.len > 0 else { return Endpoint { .. }, false; }
    let port, ok = parse_int(port_text);
    guard ok && port > 0 && port < 65536 else { return Endpoint { .. }, false; }
    return Endpoint { host: host, port: port }, true;
}

struct User { name: u8[..16], age: i64 }

// Found or not: a reference into the table, or null.
fn find_user(users: User[:], name: const u8[:]) -> User? {
    for &u in users { if u.name == name { return u; } }
    return null;
}

fn main() {
    for text in ["example.com:443", "example.com", "example.com:http", ":80", "localhost:99999"] {
        let ep, ok = parse_endpoint(text);
        if ok { print("ok   ", text, " -> ", ep.host, " port ", ep.port); } else { print("bad  ", text); }
    }

    var users: User[>..] = [];
    users.push(User { name: "ada", age: 36 });
    users.push(User { name: "grace", age: 45 });
    let g = find_user(users, "grace");
    if g {
        g.age += 1; // a narrowed optional is a writable reference
        print("found grace, now ", users[1].age);
    }
    let x = find_user(users, "nobody");
    print("nobody found: ", x != null);
}
