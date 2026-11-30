// CBOR: write a binary record, decode it strictly, read fields back.
//
// CBOR is JSON's binary cousin (RFC 8949), used by COSE, WebAuthn and
// IoT protocols. Writing is a sequence of `put_*` calls into a builder,
// heads before contents: a map says how many pairs follow. `sort_map`
// puts the keys in the deterministic order, so equal data gives equal
// bytes (and equal signatures). Decoding fills an array of nodes; the
// strict default options refuse duplicate keys, bad UTF-8 and the like.
// `diag` prints CBOR's diagnostic notation, the readable form.
//
//   goose run 08-gslib-tour/16_cbor.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import gslib.encoding.cbor;

fn main() {
    var out: u8[>..] = [];
    cbor::put_map(out, 4);
    cbor::put_text(out, "name");
    cbor::put_text(out, "goose");
    cbor::put_text(out, "legs");
    cbor::put_int(out, 2);
    cbor::put_text(out, "weight");
    cbor::put_float(out, 4.5);
    cbor::put_text(out, "id");
    cbor::put_bytes(out, "\x01\x02\x03");
    let se = cbor::sort_map(out, 0);

    var h: u8[>..] = [];
    cbor::put_hex(h, out);
    print(out.len, " bytes: ", h);

    var doc: cbor::Node[>..] = [];
    let root, e = cbor::decode(out, cbor::Options { deterministic: true, .. }, doc);
    guard e == cbor::OK else { abort(cbor::error_text(e)); }
    var d: u8[>..] = [];
    cbor::diag(out, doc, root, d);
    print("diagnostic: ", d);

    // Fields by key: map_get_text gives the value's node, or -1.
    let name, ok1 = cbor::as_text(out, doc, cbor::map_get_text(out, doc, root, "name"));
    let legs, ok2 = cbor::as_i64(doc, cbor::map_get_text(out, doc, root, "legs"));
    let w, ok3 = cbor::as_f64(doc, cbor::map_get_text(out, doc, root, "weight"));
    let missing = cbor::map_get_text(out, doc, root, "wings");
    print(name, " has ", legs, " legs and weighs ", w, "; wings found: ", missing >= 0);

    // The strict decoder: a map with key 1 twice is refused.
    var doc2: cbor::Node[>..] = [];
    let r2, e2 = cbor::decode("\xa2\x01\x01\x01\x02", cbor::Options { .. }, doc2);
    print("duplicate key: ", cbor::error_text(e2));
}
