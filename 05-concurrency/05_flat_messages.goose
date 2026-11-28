// Flat messages: a job can carry its data, not a handle to it.
//
// Teaches: "flat" means no references or slices, but variable-size parts
// are fine. A struct with a u8[] field crosses a queue as one contiguous
// copy, data included, so a worker gets real text to work on. Here each
// line of a document is sent to a worker, which counts its words and
// letters and sends back a small result. qlimit bounds how many messages
// a queue may hold; qput then returns false instead of growing it.
//
//   goose build -o build/flat 05-concurrency/05_flat_messages.goose && ./build/flat
//
// test: threads

import std;

struct Line { no: i64, text: u8[] } // variable-size, still flat
struct Stats { no: i64, words: i64, letters: i64 }

let DOC = """
    It was the best of times, it was the worst of times,
    it was the age of wisdom, it was the age of foolishness,
    it was the epoch of belief, it was the epoch of incredulity,
    it was the season of Light, it was the season of Darkness
    """;

thread_fn counter() {
    loop {
        let line = qget<Line>();
        guard line.no >= 0 else { break; }
        var letters = 0;
        for c in line.text { if ascii::is_alpha(c) { letters++; } }
        qput(Stats { no: line.no, words: words(line.text).len, letters: letters });
    }
}

fn main() {
    let workers = 3;
    qlimit<Line>(64); // at most 64 lines waiting
    var lines = 0;
    each_split(DOC, '\n') {
        if it.len > 0 {
            let queued = qput(Line { no: lines, text: it }); // the bytes are copied in
            assert(queued);
            lines++;
        }
    };
    for i in workers { qput(Line { no: -1, text: "" }); }
    var ids: i64[>..] = [];
    for i in workers { ids.push(thread_spawn(counter)); }

    var results: Stats[>..] = [];
    for i in lines { results.push(qget<Stats>()); }
    for id in ids { thread_wait(id); }
    sort(results) { a, b => a.no < b.no };
    var words_total = 0;
    for r in results {
        print("line ", r.no, ": ", r.words, " words, ", r.letters, " letters");
        words_total += r.words;
    }
    print(words_total, " words in all");
}
