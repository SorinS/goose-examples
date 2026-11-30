// sys: the operating system's own calls, the same on Linux, macOS and Windows.
//
// gslib's `sys` is Go's x/sys and os/user for Goose: the host, processes,
// users, and files by path and by descriptor, with the system's errors
// as negative numbers that `sys::error_text` puts in words and
// `sys::is_not_exist`, `is_would_block` and the like classify on any
// platform. What a machine reports (its name, PIDs, user names) differs
// from one run to the next, so this program prints facts about the
// answers, not the answers: it checks that they agree with each other.
// It writes one file in its working directory, and turns a signal into a
// value it waits for, as a daemon's main loop does (POSIX only).
//
//   goose run 08-gslib-tour/71_sys_info.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import gslib.sys;
import gslib.sys.unix;

// Octal 0600, read and write for the owner only: Goose has no octal literals.
let PRIVATE: i64 = 6 << 6;

fn must(what: const u8[:], e: i64) {
    if e < 0 { print(what, ": ", sys::error_text(e)); exit(1); }
}

fn main() {
    // The host.
    print("a host name: ", sys::hostname().len > 0, "; CPUs: ", sys::cpu_count() > 0, "; a page is a power of two: ",
          sys::page_size() & (sys::page_size() - 1) == 0);
    let m = sys::mem_info();
    print("memory available <= total: ", m.available > 0 && m.available <= m.total);

    // This process: in the process list, under its parent.
    let pid = sys::getpid();
    var listed = false;
    for p in sys::processes() { if p.pid == pid && p.ppid == sys::getppid() { listed = true; } }
    print("this process is listed, with its parent: ", listed);

    // Who runs it, and the same user looked up by id.
    var e: i64 = 0;
    let me = sys::current_user(e);
    must("current_user", e);
    let again = sys::lookup_user_id(me.uid, e);
    print("current user found again by uid: ", e == 0 && again.username == me.username);
    let nobody = sys::lookup_user("no-such-user-here", e);
    print("an unknown user: is_not_exist ", sys::is_not_exist(e));

    // A file: made, its size by stat, and locked.
    let path = "sys-example.txt";
    must("create", sys::create_file(path, "twelve bytes", PRIVATE));
    var st = sys::Stat { .. };
    must("stat", sys::stat(path, st));
    print("stat: a regular file ", st.kind == sys::KIND_FILE, ", ", st.size, " bytes, owner-only ", st.mode & 511 == PRIVATE);
    print("made again: is_exist ", sys::is_exist(sys::create_file(path, "x", PRIVATE)));
    let a = sys::open(path, sys::O_RDWR, 0);
    let b = sys::open(path, sys::O_RDWR, 0);
    must("open", min(a, b));
    must("lock", sys::lock(a, sys::LOCK_EXCLUSIVE));
    let busy = sys::lock(b, sys::LOCK_EXCLUSIVE | sys::LOCK_NONBLOCK);
    print("a second exclusive lock: is_would_block ", sys::is_would_block(busy));
    sys::lock(a, sys::LOCK_UNLOCK);
    print("after unlocking: ", sys::lock(b, sys::LOCK_EXCLUSIVE | sys::LOCK_NONBLOCK) == 0);
    sys::close(a);
    sys::close(b);
    must("unlink", sys::unlink(path));
    print("gone: is_not_exist ", sys::is_not_exist(sys::stat(path, st)));

    // A signal as a value: ask for SIGUSR1, send it to ourselves, wait.
    if sys::platform() != sys::PLATFORM_WINDOWS {
        must("notify", unix::notify(unix::sigusr1()));
        must("kill", sys::kill(pid, unix::sigusr1()));
        print("SIGUSR1 came back as a value: ", unix::wait_signal(1000) == unix::sigusr1());
    }
}
