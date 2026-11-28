// fun: functional data types for Goose: Option, Result, Either and
// Either3 to Either5, with their constructors, accessors and higher-order
// functions (map, flat_map, match_with, fold, for_each), plus do, try and
// pipes.
//
//   fun.option    Option<T>: some, none, map, flat_map, or_else, ...
//   fun.result    Result<T, E>: ok, err, try, do, map, map_err, ...
//   fun.either    Either<L, R>: left, right, swap, map_left, map_right, ...
//   fun.either3   Either3<T1, T2, T3>, and fun.either4, fun.either5
//   fun.pipe      pipe1 .. pipe10: a value through named functions
//
// This module holds the types and what the modules share. What Goose
// cannot express (IO, Task, State, Future, type classes) is in README.md,
// with the reason for each.
//
// Modes. A Goose ADT is used in fixed mode (`Option<i64>`) when its
// payloads are fixed-size, and in variable mode (`Option<u8[]>..`) when
// one may not be. The constructors and every function that builds a new
// value return variable mode, which a fixed-mode destination takes as it
// is (`let o: Option<i64> = some(5);`). Each function that reads one has
// an overload per mode: by value for fixed mode, by reference for
// variable mode, so a payload such as an owned string is not copied.

namespace fun;

// The first variant is the zero value: default<Option<T>>() is None,
// default<Result<T, E>>() is Ok of T's zero value, and
// default<Either<L, R>>() is Right of R's zero value.
enum Option<T> { None, Some { value: T } }
enum Result<T, E> { Ok { value: T }, Err { err: E } }
enum Either<L, R> { Right { value: R }, Left { value: L } }

// The messages of the must_ functions, which abort.
let NO_SUCH_ELEMENT:    const u8[:] = "fun: no such element";
let RESULT_IS_ERR:      const u8[:] = "fun: the result is an error";
let EITHER_NOT_LEFT:    const u8[:] = "fun: no such Left value";
let EITHER_NOT_RIGHT:   const u8[:] = "fun: no such Right value";
let EITHER_MISSING_ARG: const u8[:] = "fun: no such argument";
