// XML: parse a document, walk its elements, read attributes and text.
//
// A parsed `xml::Doc` is a root struct holding every node in one array;
// a node is named by its index (-1 for none), so walking is a matter of
// `root_element`, `child`, `each_element` and `attr`. The parser is built
// for documents from strangers: no DTDs, so no entity expansion (XXE,
// "billion laughs"), strict namespaces and limits, each refusal an error
// value with a line and column.
//
//   goose run 08-gslib-tour/15_xml.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.6";
import gslib.encoding.xml;

let FEED = """
    <?xml version="1.0" encoding="UTF-8"?>
    <feed xmlns="http://www.w3.org/2005/Atom">
      <title>Goose news</title>
      <entry id="1"><title>Release 1.0</title><link href="https://example.com/1"/></entry>
      <entry id="2"><title>Fish &amp; chips</title><link href="https://example.com/2"/></entry>
    </feed>
    """;

let ATOM = "http://www.w3.org/2005/Atom";

fn main() {
    var d = xml::Doc { .. };
    let e = xml::parse(d, FEED);
    guard e.code == xml::OK else { abort(e.message); }

    let feed = xml::root_element(d);
    var title: u8[>..] = [];
    xml::text_content(d, xml::child(d, feed, ATOM, "title"), title);
    print("feed: ", title, " (", xml::local_name(d, feed), " in ", xml::ns_uri(d, feed), ")");

    xml::each_element(d, feed) { el =>
        if xml::is(d, el, ATOM, "entry") {
            let id, has_id = xml::attr(d, el, "id");
            let href, has_href = xml::attr(d, xml::child(d, el, ATOM, "link"), "href");
            var t: u8[>..] = [];
            xml::text_content(d, xml::child(d, el, ATOM, "title"), t);
            print("entry ", id, ": ", t, " -> ", href);
        }
    };

    // Hostile input is refused before anything is built from it.
    var bad = xml::Doc { .. };
    let x = xml::parse(bad, "<!DOCTYPE x [<!ENTITY f SYSTEM \"file:///etc/passwd\">]><x>&f;</x>");
    print("XXE attempt: ", xml::error_name(x.code));
    var bad2 = xml::Doc { .. };
    let y = xml::parse(bad2, "<a><b></a>");
    print("mismatched tags: ", xml::error_name(y.code), " at line ", y.line, ", column ", y.column);
}
