// YAML: parse a configuration and decode it into the program's structs.
//
// `yaml::parse` builds a document of nodes (and returns the first document
// and an error with its line); a `yaml::Reader` then converts each node as
// the field's type asks, the way Go's yaml.v3 Unmarshal does: `yes` reads
// as a bool, `1001.0` as an integer. A value that does not convert is
// recorded with its line while the walk carries on, so one run reports
// every bad field, and `finish` says whether there were any.
//
//   goose run 08-gslib-tour/14_yaml.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.encoding.yaml;

// Fixed-capacity strings, so a User is fixed-size and Config can hold a
// growable array of them as its last field.
struct User { name: u8[..32], uid: i64, admin: bool }

struct Config { port: i64, timeout: f64, users: User[>..] }

let GOOD = """
    port: 8080
    timeout: 2.5
    comment: not a field, passed over
    users:
      - name: alice
        uid: 1000
        admin: yes
      - name: bob
        uid: 1001.0
    """;

let BAD = """
    port: eighty
    users:
      - name: carol
        admin: maybe
    """;

fn decode(text: const u8[:], c: Config&) -> bool, u8[>..] {
    var doc:     yaml::Node[>..] = [];
    var decoded: u8[>..]         = [];
    let first, err = yaml::parse(text, doc, decoded);
    guard err.message.len == 0 else { return false, copy(err.message); }
    guard first else { return false, str("no document"); }
    var r = yaml::reader();
    var scratch: u8[>..] = [];
    yaml::each_member(r, first.first) { key, v =>
        if key == "port" { c.port = yaml::read_int(r, v); }
        else if key == "timeout" { c.timeout = yaml::read_float(r, v); }
        else if key == "users" {
            // The type names only label error messages, in Go's spelling.
            yaml::each_item(r, v, "[]main.User") { item =>
                var u = User { name: "", uid: 0, admin: false };
                yaml::each_member(r, item, "main.User") { k, f =>
                    if k == "name" { format(u.name, yaml::read_string(r, f, scratch)); }
                    else if k == "uid" { u.uid = yaml::read_int(r, f); }
                    else if k == "admin" { u.admin = yaml::read_bool(r, f); }
                };
                c.users.push(u);
            };
        }
    };
    if !yaml::finish(r) { return false, yaml::message(r); }
    return true, str("");
}

fn main() {
    var c = Config { port: 0, timeout: 0.0, users: [] };
    let ok, msg = decode(GOOD, c);
    guard ok else { abort(msg); }
    print("port ", c.port, ", timeout ", c.timeout);
    for u in c.users { print("  ", u.name, " uid ", u.uid, " admin ", u.admin); }

    var d = Config { port: 0, timeout: 0.0, users: [] };
    let ok2, msg2 = decode(BAD, d);
    print("bad config accepted: ", ok2);
    print(msg2);
}
