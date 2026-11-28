// mathx.stats: a second module of the mathx package, imported on its own
// with `import mathx.stats;`. Only the modules a program imports are compiled.

import std;

namespace mathx;

fn mean(xs: const f64[:]) -> f64 {
    var t = 0.0;
    for x in xs { t += x; }
    return t / xs.len;
}

fn median(xs: const f64[:]) -> f64 {
    var sorted: f64[>..] = [];
    sorted.append(xs);
    sort(sorted);
    let n = sorted.len;
    return if n % 2 == 1 { sorted[n / 2] } else { (sorted[n / 2 - 1] + sorted[n / 2]) / 2.0 };
}
