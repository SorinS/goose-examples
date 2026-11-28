// Long-distance return: `return E from f`, for errors deep in a call tree.
//
// Teaches: `return E from load` returns E as the result of the innermost
// active call of `load`, from however deep inside it. The functions in
// between keep plain signatures: no error parameters, no `?` on every
// call. The compiler checks statically that every such return has a
// matching call above it, and it is implemented as a flag check per
// frame, not as unwinding. Parsers use it for every syntax error.
//
//   goose run 04-errors-and-testing/03_return_from.goose

import std;

struct User { name: u8[..16], age: i32 }

// The one place errors are handled: it returns users and an error text.
fn load(text: const u8[:]) -> User[>..], u8[] {
    var users: User[>..] = [];
    var lineno = 0;
    each_split(text, '\n') {
        lineno++;
        if it.len > 0 { users.push(parse_record(it, lineno)); }
    };
    return users, "";
}

// Note the return type: just User. No error plumbing.
fn parse_record(line: const u8[:], lineno: i64) -> User {
    let name, rest, ok = split_once(line, ',');
    guard ok else { return [], str("line ", lineno, ": expected name,age") from load; }
    return User { name: trim(name), age: parse_age(rest, lineno) };
}

// Two calls below load, and it can still bail out to it.
fn parse_age(text: const u8[:], lineno: i64) -> i32 {
    let age, ok = parse_int(trim(text));
    guard ok && age >= 0 && age < 150 else { return [], str("line ", lineno, ": bad age '", trim(text), "'") from load; }
    return age as i32;
}

fn report(text: const u8[:]) {
    let users, err = load(text);
    if err.len > 0 {
        print("error: ", err);
        return;
    }
    print("loaded ", users.len, " users: ", users);
}

fn main() {
    report("ada, 36\nlinus, 20\n");
    report("ada, 36\nlinus\n");
    report("ada, x\n");
    report("ada, 36\nmethuselah, 969\n");
}
