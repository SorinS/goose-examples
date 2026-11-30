#!/usr/bin/env python3
"""Run every example and compare it with its expected output.

    python3 scripts/run_all.py [-j N] [--only TEXT] [--update] [--build-only]
                               [--check-only] [--goose PATH] [--gslib DIR] [-v]

An example is a top-level NN-*/name.goose file; subdirectories hold the
modules, packages and data that examples import or embed. A chapter's
tests/ directory holds a package's own tests (NN-*/tests/name.goose, those
with a main), run and compared the same way, their expected output in
tests/expected/. Each example
says how it is tested on a line of its header comment:

    // test: network      built and type-checked, never run (it needs the net)
    // test: build        built and type-checked, never run (Windows only, a
                          service, or hardware this machine may not have)
    // test: threads      built natively and run; `goose run` cannot do threads
    // test: varies       run, but its output is not compared (times, entropy)
    // test: exit=N       the program is expected to end with exit status N

With no `// test:` line an example is run four ways: `goose run` at -O0,
-O2 and --debug, then built natively with `goose build` into
build/<chapter>/<name> and that binary run. Every run's stdout must equal
<chapter>/expected/<name>.txt; --update writes those files instead of
comparing. Every example, network and build-only ones included, must build natively.

Each run gets a fresh working directory under build/run/, so examples that
write files never write into the source tree.

The compiler is --goose, else $GOOSE, else `goose` on PATH, else
../goose.git/build/goose beside this repository.

The gslib examples declare the package from GitHub, pinned to a commit
(`import gslib from "SorinS/gslib@...";`), which the compiler fetches once.
--gslib DIR tests them against a local checkout instead: each chapter is
copied to build/src/<chapter>/ with that one line rewritten to a path
source for DIR, and the copies are built and run.

--check-only runs `goose check` on every example and nothing else;
--build-only builds every example natively and runs nothing.
Exit status 1 if anything failed.
"""

import argparse
import concurrent.futures
import os
import re
import shutil
import subprocess
import sys
import time

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
BUILD = os.path.join(ROOT, "build")
RUN_TIMEOUT = 120


def find_goose(explicit):
    for cand in (explicit, os.environ.get("GOOSE"), shutil.which("goose"),
                 os.path.join(ROOT, "..", "goose.git", "build", "goose")):
        if cand and os.path.isfile(cand) and os.access(cand, os.X_OK):
            return os.path.abspath(cand)
    sys.exit("no goose compiler: pass --goose PATH or set GOOSE")


GSLIB_LINE = re.compile(r'^import gslib from "[^"]*";', re.M)


def stage_chapters(chapters, gslib):
    """Copy chapters to build/src/ with the gslib declaration pointing at gslib."""
    target = f'import gslib from "{os.path.abspath(gslib)}";'
    for chapter in chapters:
        dst = os.path.join(BUILD, "src", chapter)
        shutil.rmtree(dst, ignore_errors=True)
        shutil.copytree(os.path.join(ROOT, chapter), dst, ignore=shutil.ignore_patterns("expected"))
        for dirpath, _, files in os.walk(dst):
            for f in files:
                if f.endswith(".goose"):
                    path = os.path.join(dirpath, f)
                    with open(path, encoding="utf-8") as fh:
                        text = fh.read()
                    new = GSLIB_LINE.sub(lambda m: target, text)
                    if new != text:
                        with open(path, "w", encoding="utf-8", newline="\n") as fh:
                            fh.write(new)


def discover(only):
    examples = []
    for chapter in sorted(os.listdir(ROOT)):
        cdir = os.path.join(ROOT, chapter)
        if not (os.path.isdir(cdir) and re.match(r"\d\d-", chapter)):
            continue
        for name in sorted(os.listdir(cdir)):
            if name.endswith(".goose"):
                rel = f"{chapter}/{name}"
                if not only or any(o in rel for o in only):
                    examples.append((chapter, name[:-6]))
        # A package's own tests: <chapter>/tests/*.goose with a main (the
        # shared helpers have none), run and compared like the examples.
        tdir = os.path.join(cdir, "tests")
        if os.path.isdir(tdir):
            for name in sorted(os.listdir(tdir)):
                if name.endswith(".goose") and "fn main()" in open(os.path.join(tdir, name), encoding="utf-8").read():
                    rel = f"{chapter}/tests/{name}"
                    if not only or any(o in rel for o in only):
                        examples.append((f"{chapter}/tests", name[:-6]))
    return examples


def markers(path):
    """The `// test:` words of an example's leading comment block."""
    found = {}
    with open(path, encoding="utf-8") as f:
        for line in f:
            s = line.strip()
            if not s.startswith("//"):
                break
            m = re.match(r"//\s*test:\s*(.*)", s)
            if m:
                for word in m.group(1).split():
                    k, _, v = word.partition("=")
                    found[k] = v
    return found


def run(cmd, cwd, timeout=RUN_TIMEOUT):
    t0 = time.time()
    try:
        p = subprocess.run(cmd, cwd=cwd, capture_output=True, timeout=timeout)
        return p.returncode, p.stdout.decode("utf-8", "replace"), p.stderr.decode("utf-8", "replace"), time.time() - t0
    except subprocess.TimeoutExpired:
        return -1, "", f"timed out after {timeout} s", time.time() - t0


def fresh_dir(*parts):
    d = os.path.join(BUILD, "run", *parts)
    shutil.rmtree(d, ignore_errors=True)
    os.makedirs(d)
    return d


def test_one(goose, chapter, name, opts):
    src = os.path.join(BUILD, "src", chapter, f"{name}.goose") if opts.gslib else \
        os.path.join(ROOT, chapter, f"{name}.goose")
    rel = f"{chapter}/{name}.goose"
    mk = markers(src)
    exe = os.path.join(BUILD, chapter, name)
    expected_path = os.path.join(ROOT, chapter, "expected", f"{name}.txt")
    want_exit = int(mk.get("exit", "0") or 0)
    compare = "varies" not in mk and "network" not in mk and "build" not in mk
    problems = []
    outputs = []

    def check_run(label, code, out, err):
        if code != want_exit:
            tail = (err.strip().splitlines() or out.strip().splitlines() or ["(no output)"])[-6:]
            problems.append(f"{label}: exit status {code}, wanted {want_exit}")
            problems.extend("    " + t for t in tail)
            return
        outputs.append((label, out))

    if opts.check_only:
        code, out, err, _ = run([goose, "check", src], ROOT, timeout=600)
        if code != 0:
            problems.append("check failed")
            problems.extend("    " + t for t in err.strip().splitlines()[-8:])
        return rel, ("FAIL" if problems else "check"), problems
    # Network and build-only examples: type-checked and built, never run.
    never_run = "network" in mk or "build" in mk
    if never_run:
        code, out, err, _ = run([goose, "check", src], ROOT, timeout=600)
        if code != 0:
            problems.append("check failed")
            problems.extend("    " + t for t in err.strip().splitlines()[-8:])
    # Everything but threaded, network and build-only examples runs in-process too.
    if not never_run and "threads" not in mk and not opts.build_only:
        for flags in (["-O0"], ["-O2"], ["--debug"]):
            label = "run " + " ".join(flags)
            code, out, err, _ = run([goose, "run", *flags, src], fresh_dir(chapter, name, flags[0].strip("-")))
            check_run(label, code, out, err)
    # Every example builds natively.
    os.makedirs(os.path.dirname(exe), exist_ok=True)
    code, out, err, _ = run([goose, "build", "-o", exe, src], ROOT, timeout=600)
    if code != 0:
        problems.append("goose build failed")
        problems.extend("    " + t for t in (err + out).strip().splitlines()[-8:])
    elif not never_run and not opts.build_only:
        code, out, err, _ = run([exe], fresh_dir(chapter, name, "native"))
        check_run("native", code, out, err)

    if compare and outputs and not problems:
        if opts.update:
            os.makedirs(os.path.dirname(expected_path), exist_ok=True)
            with open(expected_path, "w", encoding="utf-8", newline="\n") as f:
                f.write(outputs[0][1])
        elif not os.path.isfile(expected_path):
            problems.append(f"no expected output: {os.path.relpath(expected_path, ROOT)} (run with --update)")
        else:
            with open(expected_path, encoding="utf-8") as f:
                want = f.read()
            for label, out in outputs:
                if out != want:
                    problems.append(f"{label}: output differs from expected/{name}.txt")
                    wl, gl = want.splitlines(), out.splitlines()
                    for i in range(max(len(wl), len(gl))):
                        a = wl[i] if i < len(wl) else "<missing>"
                        b = gl[i] if i < len(gl) else "<missing>"
                        if a != b:
                            problems.append(f"    line {i + 1}: wanted {a!r}")
                            problems.append(f"    line {i + 1}:    got {b!r}")
                            break
    if compare and len({o for _, o in outputs}) > 1 and not any("differs" in p for p in problems):
        problems.append("the runs printed different output")
    kind = "network" if "network" in mk else "build" if "build" in mk else "threads" if "threads" in mk else "run"
    return rel, ("FAIL" if problems else kind), problems


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("-j", "--jobs", type=int, default=4)
    ap.add_argument("--only", action="append", default=[], help="run examples whose path contains TEXT")
    ap.add_argument("--update", action="store_true", help="write expected outputs instead of comparing")
    ap.add_argument("--build-only", action="store_true", help="build every example natively, run nothing")
    ap.add_argument("--check-only", action="store_true", help="goose check every example, run nothing")
    ap.add_argument("--goose")
    ap.add_argument("--gslib", help="test the gslib examples against this checkout")
    ap.add_argument("-v", "--verbose", action="store_true")
    opts = ap.parse_args()

    goose = find_goose(opts.goose)
    examples = discover(opts.only)
    if not examples:
        sys.exit("no examples matched")
    if opts.gslib:
        if not os.path.isfile(os.path.join(opts.gslib, "gslib.goose")):
            sys.exit(f"--gslib {opts.gslib}: no gslib.goose there")
        stage_chapters(sorted({c.split("/")[0] for c, _ in examples}), opts.gslib)
    print(f"{len(examples)} examples, compiler {goose}, gslib "
          + (os.path.abspath(opts.gslib) if opts.gslib else "as declared (GitHub)"), flush=True)
    t0 = time.time()
    counts = {}
    failed = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, opts.jobs)) as pool:
        futures = [pool.submit(test_one, goose, c, n, opts) for c, n in examples]
        for fut in futures:
            rel, status, problems = fut.result()
            counts[status] = counts.get(status, 0) + 1
            if status in ("FAIL", "skip") or opts.verbose:
                print(f"{status:8} {rel}", flush=True)
                for p in problems:
                    print("         " + p, flush=True)
            if status == "FAIL":
                failed.append(rel)
    passed = sum(v for k, v in counts.items() if k not in ("FAIL", "skip"))
    detail = ", ".join(f"{counts[k]} {k}" for k in ("run", "threads", "network", "build", "check") if k in counts)
    print(f"\n{passed} passed ({detail}), {counts.get('FAIL', 0)} failed, {counts.get('skip', 0)} skipped"
          f"  ({time.time() - t0:.0f} s)")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
