// Saving data as bytes: to_bytes, from_bytes and bytes_of.
//
// Teaches: a Goose array is contiguous bytes with no pointers, and
// self-relative links (T&<u32>) mean the same thing wherever the bytes
// sit. So saving an array is writing its bytes, and loading is reading
// them back: to_bytes makes a framed image, from_bytes<T> verifies an
// image before it becomes a value (framing, tags, lengths, and that every
// link points at an element of the same image), and a corrupt or hostile
// file gives false, never a wild reference. It checks safety, not
// integrity: use a checksum to know a file is the one you wrote.
//
//   goose run 06-stdlib-and-os/10_serialize.goose

import std;
import os;

// A binary search tree in one array, with 4-byte self-relative links.
struct Node { word: u8[..12], count: i32, left: Node&<u32>?, right: Node&<u32>? }

fn add(tree: Node[>..]&, word: const u8[:]) {
    if tree.len == 0 {
        tree.push(Node { word: word, count: 1 });
        return;
    }
    var cur .= tree[0];
    loop {
        let c = compare(word, cur.word);
        if c == 0 {
            cur.count += 1;
            return;
        }
        if c < 0 {
            let l = cur.left;
            if l {
                cur .= l;
                continue;
            }
            cur.left .= tree.push(Node { word: word, count: 1 });
            return;
        }
        let r = cur.right;
        if r {
            cur .= r;
            continue;
        }
        cur.right .= tree.push(Node { word: word, count: 1 });
        return;
    }
}

fn lookup(tree: Node[:], word: const u8[:]) -> i64 {
    if tree.len == 0 { return 0; }
    var cur: Node? = tree[0];
    while cur {
        let c = compare(word, cur.word);
        if c == 0 { return cur.count; }
        cur .= if c < 0 { cur.left } else { cur.right };
    }
    return 0;
}

fn main() {
    var tree: Node[>..] = [];
    each_word("the quick brown fox jumps over the lazy dog the fox") { add(tree, it); };

    let image = tree.to_bytes();
    guard write_file("tree.bin", image) else { abort("cannot write tree.bin"); }
    print("saved ", tree.len, " nodes in ", image.len, " bytes");

    var bytes: u8[>..] = [];
    guard read_file("tree.bin", bytes) else { abort("cannot read tree.bin"); }
    var loaded, ok = from_bytes<Node[>..]>(bytes);
    print("loaded: ", ok, ", ", loaded.len, " nodes, 'the' x", lookup(loaded, "the"), ", 'fox' x", lookup(loaded, "fox"));
    add(loaded, "goose"); // an ordinary array: it can grow
    print("after adding goose: ", loaded.len, " nodes, 'goose' x", lookup(loaded, "goose"));

    // Tamper with a link in the last node and the verifier refuses the image.
    bytes[bytes.len - 3] = 200;
    var bad, bad_ok = from_bytes<Node[>..]>(bytes);
    print("tampered image accepted: ", bad_ok, ", nodes ", bad.len);
    delete_file("tree.bin");
}
