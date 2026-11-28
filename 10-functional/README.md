# 10-functional: Option, Result, Either and pipes

This chapter teaches functional data types with `fun`, the package from
[fungoose](https://github.com/SorinS/fungoose), copied into `pkgs/fun/`.
The examples, in reading order:

- `01_option.goose`: a value that may not be there: `some`, `none`, `or_else`, `map`, `flat_map`, `match_with`.
- `02_result.goose`: errors as values: `ok`, `err`, chaining with `flat_map`, `map_err`, `try` from Go-style pairs, `do` with exceptions.
- `03_either.goose`: one of two meaningful types: `left`, `right`, `swap`, `match_with`, `for_each`.
- `04_pipes.goose`: `pipe2` to `pipe4` over plain values and Options, and a nested function as a step.
- `05_config.goose`: Option, Result and Either together, reading ports from config lines.

`tests/` holds the package's own tests, run by `make test` like the
examples. What follows is the package's README.

## fun

Functional data types for Goose: `Option`, `Result`, `Either` and
`Either3` to `Either5`, with their constructors, accessors and higher-order
functions, plus `do`, `try` and pipes. The package is `fun`, and every
function is in namespace `fun`.

| Module | What |
|---|---|
| `fun` | the types `Option<T>`, `Result<T, E>`, `Either<L, R>` |
| `fun.option` | `some`, `none`, `map`, `flat_map`, `or_else`, `match_with`, `fold`, ... |
| `fun.result` | `ok`, `err`, `try`, `do`, `map`, `map_err`, `flat_map`, `to_either`, ... |
| `fun.either` | `left`, `right`, `swap`, `map_left`, `map_right`, `flat_map_left`, ... |
| `fun.either3`, `fun.either4`, `fun.either5` | `Either3<T1, T2, T3>` to `Either5`: `is_arg1`, `map_arg2`, `match_with`, ... |
| `fun.pipe` | `pipe1` .. `pipe10`: a value through named functions |

```goose
import fun from "./pkgs/fun";       // in this chapter; a program of yours names its own path or GitHub
import fun.option;
import fun.result;

fn parse_port(text: const u8[:]) -> fun::Result<i64, i64>.. {
    let n, ok = parse_int(text);
    if !ok { return fun::err<i64>(E_SYNTAX); }
    return fun::ok<i64>(n);
}

let port = field.match_with(parse_port) { fun::err<i64>(E_MISSING) };   // Option -> Result
let checked = port.flat_map(in_range);                                  // Result -> Result
print(checked.map() { it + 1 }.or_else(80));
```

`05_config.goose` reads ports from config lines with Option, Result
and Either together.

## Functional programming in Goose

Goose has what these types are made of: algebraic data types (generic
`enum`s, `match` that must cover every variant), generic functions
specialized per type, and functions that take function values, inlined at
each call with no closure and no indirect call. So `Option<T>` is an
`enum`, and `o.map() { it * 2 }` compiles to the `match` it stands for.

What Goose has not got is a function as a value at run time: a function
value is a compile-time argument, which cannot be stored, returned or put
in a struct (spec §7.6). Nor has it interfaces or type classes. What needs
those is not here; see [What Goose cannot do](#what-goose-cannot-do).

### Calling

* `o.map()` calls `fun::map(o)` (UFCS). A call with a block keeps its
  parentheses: `o.map() { it + 1 }`, not `o.map { ... }`, which reads as a
  variant literal.
* Goose takes one trailing block per call, and other function values by
  name: `fun::fold(o, on_some) { on_none }`, where `on_some` is a function
  or a nested function (which may use the caller's locals).
* A block's `return` returns from the enclosing function, so a block can
  stop the whole computation, as `?` does in Rust.
* Constructors name the types their argument does not give: `none<i64>()`;
  `ok<E>(value)` and `err<T>(e)`; `left<R>(value)` and `right<L>(value)`;
  `either3_arg2<T1, T3>(value)`, the others in order.
* `match_with` is the match as a function (`match` is a keyword). The
  getters `get_left` and `get_right` stand beside the constructors `left`
  and `right`.
* A callback returns one value (a block cannot end in two): a step that
  may fail returns an `Option<T>` or a `Result<T, E>`, and `flat_map`
  takes it.

### Modes

A Goose ADT is used in *fixed mode* (`Option<i64>`), whose size is that of
its largest variant, when its payloads are fixed-size, and in *variable
mode* (`Option<u8[]>..`) when one may not be, such as an owned string
(spec §3.5).

* Constructors, and the functions that build a new value, return variable
  mode. A fixed-mode destination takes it as it is:
  `let o: fun::Option<i64> = fun::some(5);`, or a struct field of type
  `fun::Option<i64>`. `let o = fun::some(5);` keeps variable mode.
* Each function that reads one has an overload per mode: fixed mode by
  value, variable mode by reference, so an owned payload is not copied.
* A variable-mode *temporary* does not bind to a reference, so an owned
  payload is put in a `let` before a reader is called on it:
  `let lens = r.map() { it.len }; lens.or_else(0)`. A temporary of
  fixed-size types needs no `let`: the fixed-mode overload takes it.
* `==` compares two values of one mode; `fun::equal(a, b)` compares any
  two.
* Slices, references and index types are fixed-size: an ADT holding one is
  best held in fixed mode, where everything works. In variable mode the
  readers work; the functions that move a payload into a new value
  (`swap`, `to_either`, and `map_*` keeping the other variant) need
  `copy`, which Goose refuses for a slice (see
  [the compiler](#what-this-found-in-the-compiler)).
* A function given to `match_with` or `fold` returns one type for both
  cases, mode included: a function declared `-> fun::Option<i64>` (fixed)
  beside a block returning `fun::none<i64>()` (variable) is a mismatch;
  declare it `-> fun::Option<i64>..`.

### Types that change

`map`, `flat_map`, `map_left`, `map_arg2` and the others take a function
that may return another type: `Option<i64>` maps to `Option<f64>` or to
`Option<u8[]>`; `map_value` keeps the type.

Goose cannot name the type a function value returns. Such a function
returns `some(F(value))` at once; for `None` it needs a `None` of that
type, and takes the type the way std's `map` takes its element type: from
a push into an empty array (`var out = []`), here a push that never runs,
in a loop over an empty array of T (fixed mode) or behind a null `T?`
(variable mode). The function value is never called for it. So a
variable-mode ADT whose payload is itself an optional reference
(`Option<i64?>..`) cannot be mapped (`i64??` is not a type); in fixed mode
it can.

### Values and errors

* `Result<T, E>` has the error's type as a parameter: an error code, a
  message, a struct. `tuple_to_result` and `try` take E's zero value for
  success, which suits error codes with 0 for success.
* `do<E>() { ... }` runs a block and catches what it throws with std's
  `exception` module (`exception::throw(e)`, of type E): Ok of the block's
  value, or Err of what was thrown, from however deep it was thrown.
  `abort` is not caught.
* `get`, `or_empty`, `unpack`, `error`, `emptyable_to_option` and
  `tuple_to_result` use the zero value (`default<T>()`), which Goose has
  for fixed-size types only, and not for an index type (`u32 in xs`).
  `try` takes fixed-size types: a local value that may own its storage
  cannot be put into the Result it returns.
* The first variant is the zero value: `default<Option<T>>()` is None,
  `default<Result<T, E>>()` is Ok of T's zero value, and
  `default<Either<L, R>>()` is Right of R's zero value.
* The `must_` functions abort, with `fun: no such element` and the like.

## The functions

Option: `some`, `none`, `tuple_to_option`, `emptyable_to_option`,
`pointer_to_option`; `is_present`, `is_some`, `is_absent`, `is_none`,
`size`, `equal`; `get`, `must_get`, `or_else`, `or_empty`; `for_each`,
`match_with`, `fold`, `map`, `map_value`, `map_none`, `flat_map`.

Result: `ok`, `err`, `tuple_to_result`, `try`, `do`; `is_ok`, `is_error`,
`equal`; `error`, `get`, `must_get`, `or_else`, `or_empty`, `to_either`;
`for_each`, `match_with`, `fold`, `map`, `map_value`, `map_err`,
`flat_map`.

Either: `left`, `right`; `is_left`, `is_right`, `equal`; `get_left`,
`get_right`, `must_left`, `must_right`, `unpack`, `left_or_else`,
`right_or_else`, `left_or_empty`, `right_or_empty`, `swap`; `for_each`,
`match_with`, `fold` (Right is the success), `map_left`, `map_right`,
`flat_map_left`, `flat_map_right`.

Either3 to Either5: `either3_arg1` .. `either5_arg5`; for each argument k
`is_argk`, `get_argk`, `must_argk`, `argk_or_else`, `argk_or_empty`,
`map_argk`; and `equal`, `unpack`, `for_each`, `match_with`.

`pipe1(x, f)` .. `pipe10`: `pipe3(x, f, g, h)` is `h(g(f(x)))`, for any
value.

## What Goose cannot do

* **`IO`, `Task`, `State`, `Reader`, `Future`**, and their combinations
  with Either. Each is a function waiting to run: an IO holds a `() -> R`,
  a State an `S -> (A, S)`, a Future a callback and a thread. A Goose
  function value is a compile-time argument and cannot be stored,
  returned, or put in a struct (spec §7.6), so there is nothing to hold
  the function, and no way to run one later. Calling the function where it
  is, which is all Goose could do, is not what these types are for. A
  future could be built on Goose's threads (spec §11.2), with the work
  passed to the thread at the call; it would be another design.
* **Type classes** (Functor, Monad, Foldable, Filterable, Monoid). Goose
  has no interfaces or traits, and no higher-kinded types: code cannot be
  generic over "any monad". It has the same names on every type instead
  (`map`, `flat_map`, `fold`, `for_each`), and a generic function can call
  them on whichever type it gets, checked when it is instantiated.
* **Composing functions into new functions**: currying, partial
  application, point-free `f . g`, or pipes of functions that other
  functions return (`pipe2(o, map(f), flat_map(g))`). A function cannot be
  returned, so each step is a named function
  (`fn inc(o: fun::Option<i64>) -> fun::Option<i64>.. { o.map(f) }`).
* **A reference into the payload** (an Option as a pointer). A fixed-mode
  ADT may be overwritten by another variant, so Goose forbids a reference
  into its payload (spec §3.5); `must_get` and `get` give the value.
* **Serialization** (JSON, binary, SQL): it needs reflection or
  interfaces.
* **Laziness**: Goose evaluates eagerly, so there are no infinite or lazy
  structures.

## What this found in the compiler

Each reproduces with goose.git's master (v2026.3-252-g2ed1a63d) and with
v2026.3-254-gd402d2c7; the library works around each one.

* **A non-fixed field handed to a function value.** For `p.name` of type
  `u8[]` and `fn ap<F>(p: P&) { F(p.name) }`, a block (`ap(p) { it.len }`)
  fails, "p.name is not fixed-size and is not copied implicitly", though a
  block's parameter is untyped and should bind by reference (spec §7.2).
  `F(&p.name)` compiles, and draws "redundant &" when F is a named
  function taking `u8[]&`. fungoose writes `&`, so passing a named function
  that takes a reference to a variable-mode function shows that warning.
* **`copy` of a slice.** "copy takes a value or a reference, not a slice",
  and no other spelling copies an owned value and passes a slice alike, so
  generic code cannot move a payload that may be either. std has the same
  gap: `filter` over an array of slices fails in its `copy(x)`.
* **`default<ADT>()` inside an expression** has the type of its first
  variant: `check(default<fun::Result<i64, i64>>().or_else(-1) == 0)`
  finds no `or_else` for `fun::Result<i64, i64>.Ok`, while
  `print(default<fun::Result<i64, i64>>().or_else(-1))` and a typed `let`
  work.
* **`==` and the two modes.** `a == b` needs both in one mode, though a
  variable-mode value converts to fixed mode on assignment.

## Tests

```sh
make test                                          # from the repository's root: the tests with every example
python3 scripts/run_all.py --only 10-functional    # this chapter alone
python3 10-functional/pkgs/fun/scripts/gen.py [--check]   # rewrite (or check) the generated modules
```

`option.goose`, `result.goose`, `either.goose`, `either3.goose` to
`either5.goose` are written by `scripts/gen.py`: each function once, put
out in both modes. Each test calls every function in fixed mode, in
variable mode with fixed-size types, and with an owned string:

| Test | Checks |
|---|---|
| `tests/option.goose` | 130 |
| `tests/result.goose` | 129 (with `do` and `try`) |
| `tests/either.goose` | 117 |
| `tests/either_n.goose` | 829 (Either3 to Either5, every argument) |
| `tests/pipe.goose` | 17 |
| `tests/slices.goose` | 26 (slices, references and index types; functions returning them) |

In this repository the 6 tests run with every example in `make test`: at
-O0, -O2 and --debug, and built natively.

## Requirements

goose.git's master (tested from v2026.3-252-g2ed1a63d). No C, no
libraries; `fun.result` imports std's `exception` module, for `do`.

## Starting point

The API started from Go's [samber/mo](https://github.com/samber/mo)
(v1.17.0), and differs where Goose does: snake_case names, `match_with`
for `Match`, a `Result` with an error type parameter rather than Go's
`error` interface, one `map` that may change the type where mo has a
method and a function, and callbacks returning an Option or a Result
where mo's return two values.
