// Command-line arguments, environment variables and exit codes.
//
// Teaches: os::args() gives the arguments as an indexable array of slices
// (argument 0 is the program); env(name, out) appends a variable's value
// and says whether it was set; exit(code) sets the status. A tiny flag
// parser shows split_once on "--name=value".
//
//   goose run 06-stdlib-and-os/02_args_and_env.goose -- --name=goose --loud extra
//   goose build -o build/args 06-stdlib-and-os/02_args_and_env.goose && ./build/args --name=goose
//
// (With no arguments it prints the defaults, which is what the tests check.)

import std;
import os;

fn main() {
    let argv = args();
    var name: u8[>..] = [];
    name.append("world");
    var loud = false;
    var rest: (const u8[:])[>..] = [];
    for a, i in argv {
        guard i > 0; // skip the program itself
        if starts_with(a, "--") {
            let key, value, has_value = split_once(a[2..], '=');
            if key == "name" && has_value {
                name.clear();
                name.append(value);
            } else if key == "loud" {
                loud = true;
            } else {
                print("unknown flag ", a);
                exit(2);
            }
        } else {
            rest.push(a);
        }
    }
    var greeting = str("hello, ", name);
    if loud { to_upper(greeting); }
    print(greeting, if rest.len > 0 { str(" (+", rest.len, " more)") } else { str("") });

    // Read an environment variable; don't print its value in a test,
    // since it differs between machines.
    var path: u8[>..] = [];
    let has_path = env("PATH", path);
    print("PATH is set: ", has_path && path.len > 0);
    var unset: u8[>..] = [];
    print("GOOSE_EXAMPLES_UNSET is set: ", env("GOOSE_EXAMPLES_UNSET", unset));
}
