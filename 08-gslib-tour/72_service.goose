// Service: one program that runs as a Windows service, a systemd unit or a launchd agent.
//
// A service is an ordinary program with a different main loop: the system
// starts it, it reports that it is running, and it must notice "stop"
// (and on POSIX SIGTERM, SIGHUP for reload) instead of Ctrl+C.
// `service::begin` sets that up for whichever system this is, and also
// works from a console, so the same binary can be tried by hand.
// `service::wait(ms)` returns an event or EV_NONE after the timeout, which
// is the program's tick. `service::command` gives the program the usual
// verbs: install (writing the unit, plist or SCM entry, with the
// program's other arguments as the service's), start, stop, restart,
// status, uninstall. `--user` picks a user's systemd unit or launchd
// agent, which needs no root; a Windows service needs an administrator.
//
//   goose build 08-gslib-tour/72_service.goose
//   ./72_service [--user] install FILE    then start, status, stop, uninstall
//   ./72_service FILE                     runs it here; Ctrl+C stops it
//   ./72_service unit                     shows the systemd unit it would install
//
// test: build
import std;
import os;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.service;

let NAME: const u8[:] = "goose-heartbeat";

fn run() -> i32 {
    var c = service::config(NAME, "Goose heartbeat", "Writes a line a second to a file");
    var rest: const u8[:][>..] = [];
    for a in args() { if a == "--user" { c.user_level = true; } else { rest.push(a); } }
    if rest.len == 2 && rest[1] == "unit" {
        c.args.push("/tmp/heartbeat.log");
        print(service::systemd_unit(c, service::exe_path()));
        return 0;
    }
    let rc = service::command(c, rest);     // a verb: done, and its exit status
    if rc >= 0 { return rc as! i32; }

    let mode = service::begin(NAME);
    guard mode >= 0 else { write_stderr(str("heartbeat: ", service::error_text(-mode), "\n")); return 1; }
    guard rest.len >= 2 else {
        service::log(NAME, service::LOG_ERROR, "heartbeat: no file to write to");
        service::end(2);
        return 2;
    }
    let path = rest[1];
    append_file(path, if mode == service::MODE_SERVICE { "started as a service\n" } else { "started by hand\n" });
    var n = 0;
    while true {
        let ev = service::wait(1000);
        if service::is_stop(ev) { break; }
        if ev == service::EV_RELOAD { append_file(path, "reload\n"); }
        else if ev == service::EV_NONE { n++; append_file(path, str("beat ", n, "\n")); }
    }
    append_file(path, "stopped\n");
    service::log(NAME, service::LOG_INFO, "heartbeat: stopped");
    service::end(0);
    return 0;
}

fn main() { exit(run()); }
