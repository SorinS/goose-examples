// fun.pipe: a value through named functions: pipe3(x, f, g, h) is
// h(g(f(x))). Each step is a function or a nested function (for a step
// that needs locals): Goose's function values cannot be returned (spec
// §7.6), so a step is not a function that another function makes. The
// value may be anything, not only an Option, a Result or an Either.

namespace fun;

fn pipe1<F1>(x) { F1(x) }
fn pipe2<F1, F2>(x) { F2(F1(x)) }
fn pipe3<F1, F2, F3>(x) { F3(F2(F1(x))) }
fn pipe4<F1, F2, F3, F4>(x) { F4(F3(F2(F1(x)))) }
fn pipe5<F1, F2, F3, F4, F5>(x) { F5(F4(F3(F2(F1(x))))) }
fn pipe6<F1, F2, F3, F4, F5, F6>(x) { F6(F5(F4(F3(F2(F1(x)))))) }
fn pipe7<F1, F2, F3, F4, F5, F6, F7>(x) { F7(F6(F5(F4(F3(F2(F1(x))))))) }
fn pipe8<F1, F2, F3, F4, F5, F6, F7, F8>(x) { F8(F7(F6(F5(F4(F3(F2(F1(x)))))))) }
fn pipe9<F1, F2, F3, F4, F5, F6, F7, F8, F9>(x) { F9(F8(F7(F6(F5(F4(F3(F2(F1(x))))))))) }
fn pipe10<F1, F2, F3, F4, F5, F6, F7, F8, F9, F10>(x) { F10(F9(F8(F7(F6(F5(F4(F3(F2(F1(x)))))))))) }
