// JSON: read straight into your own structs, and write it back.
//
// JSON is in Goose's standard library (`import json;`), not in gslib, but
// every gslib protocol that speaks JSON (JOSE, ACME, OAuth, WebAuthn) uses
// it this way. The reader builds no tree: you walk the text with a block
// per object or array, reading each value as the type you expect, and
// `skip` what you do not need. Errors are sticky, so you check once at the
// end with `finish`. Writing appends to a builder; you write the brackets.
//
//   goose run 08-gslib-tour/13_json.goose
import std;
import json;

struct Item { sku: u8[..16], qty: i64, price: f64 }

let ORDER = """
    { "id": 1001, "customer": "alice", "note": null,
      "items": [ { "sku": "SKU-441", "qty": 2, "price": 19.99 },
                 { "sku": "SKU-7", "qty": 1, "price": 5.0, "gift": true } ] }
    """;

fn read_items(text: const u8[:], items: Item[>..]&) -> bool, u8[>..] {
    var r = json::reader(text);
    var scratch: u8[>..] = [];
    json::each_member(r) { key =>
        if key == "items" {
            json::each_element(r) {
                var it = Item { sku: "", qty: 0, price: 0.0 };
                json::each_member(r) { k =>
                    if k == "sku" { format(it.sku, json::read_string(r, scratch)); }
                    else if k == "qty" { it.qty = json::read_int(r); }
                    else if k == "price" { it.price = json::read_number(r); }
                    else { json::skip(r); }                 // "gift": not ours
                };
                items.push(it);
            };
        } else {
            json::skip(r);                                  // id, customer, note
        }
    };
    if !json::finish(r) { return false, json::message(r); }
    return true, str("");
}

fn main() {
    var items: Item[>..] = [];
    let ok, err = read_items(ORDER, items);
    guard ok else { abort(err); }
    var total = 0.0;
    for it in items {
        print(it.sku, " x", it.qty, " at ", it.price);
        total += it.qty * it.price;
    }

    // Writing: a summary object.
    var out: u8[>..] = [];
    out.push('{');
    json::format_key(out, "lines");
    json::format_int(out, items.len);
    out.push(',');
    json::format_key(out, "total");
    json::format_number(out, total);
    out.push(',');
    json::format_key(out, "memo");
    json::format_string(out, "quote \" and newline \n escaped");
    out.push('}');
    print(out);

    // Malformed input is an error value with its position.
    var none: Item[>..] = [];
    let ok2, err2 = read_items("{ \"items\": [ { \"qty\": 2 ] }", none);
    print("malformed: ", ok2, ", ", err2);
}
