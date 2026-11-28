// embed_file: ship data inside the executable.
//
// Teaches: embed_file("path") reads a file when the program is
// *compiled*, relative to this source file, and gives its bytes as a
// const u8[:] in static data. The program needs no data files at run
// time and does not care what its working directory is. (For files a
// program reads at run time and ships beside itself, os::resource_dir()
// gives the directory to find them in.)
//
//   goose run 06-stdlib-and-os/05_embed_file.goose

import std;

let MOTD = embed_file("data/motd.txt");

fn main() {
    print(MOTD.len, " bytes embedded");
    var n = 0;
    each_split(trim_end(MOTD), '\n') {
        n++;
        print(n, "| ", it);
    };
}
