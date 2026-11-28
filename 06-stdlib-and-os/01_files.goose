// Files and directories with the `os` module.
//
// Teaches: read_file appends a whole file to a builder; write_file,
// append_file and write_file_atomic write one; list_dir appends sorted
// names; all of them return a bool rather than raising anything. Paths
// are UTF-8 and relative to the current directory. (The test runner gives
// each run a fresh working directory, so this writes nothing into the
// repository.)
//
//   goose run 06-stdlib-and-os/01_files.goose

import std;
import os;

fn main() {
    let dir = "files_demo";
    guard make_dir(dir) else { abort("cannot make files_demo"); }

    let notes = str(dir, "/notes.txt");
    guard write_file(notes, "first line\n") else { abort("write failed"); }
    append_file(notes, "second line\n");
    append_file(notes, "third line\n");

    var text: u8[>..] = [];
    guard read_file(notes, text) else { abort("read failed"); }
    var n = 0;
    each_split(trim_end(text), '\n') {
        n++;
        print(n, ": ", it);
    };

    // write_file_atomic: readers see the old file or the whole new one,
    // never half of it. Use it for saves and settings.
    write_file_atomic(str(dir, "/settings.ini"), "volume=7\n");
    write_file(str(dir, "/b.txt"), "b");
    write_file(str(dir, "/a.txt"), "a");

    var names: u8[>..] = [];
    list_dir(dir, names); // one name per line, sorted bytewise
    print("files: ", split(trim_end(names), '\n'));

    var missing: u8[>..] = [];
    print("read a missing file: ", read_file("no/such/file", missing), ", appended ", missing.len, " bytes");
    print("exists: ", file_exists(notes), ", is_dir: ", is_dir(dir), ", notes is a dir: ", is_dir(notes));

    rename_file(str(dir, "/b.txt"), str(dir, "/c.txt"));
    each_split(trim_end(names), '\n') { delete_file(str(dir, "/", it)); };
    delete_file(str(dir, "/c.txt"));
    print("cleaned up: ", delete_dir(dir), ", still there: ", is_dir(dir));
}
