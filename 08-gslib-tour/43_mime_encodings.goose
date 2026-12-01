// MIME encodings: quoted-printable bodies, RFC 2047 encoded-words in
// headers, Content-Type values with parameters, and types for file names.
//
// Mail was built for 7-bit ASCII in lines of under 1000 bytes, so anything
// else is wrapped. A body goes quoted-printable: ASCII stays readable,
// other bytes become =XX, long lines get a soft break (an = at the end).
// A header cannot hold a body's encodings, so a non-ASCII name or subject
// becomes an encoded-word, =?charset?Q-or-B?text?=. Content-Type and
// Content-Disposition are a type plus parameters, quoted and sometimes in
// pieces (RFC 2231); `parse_media_type` undoes all of that. gslib's mime
// follows Go's mime package, results and leniencies included.
//
//   goose run 08-gslib-tour/43_mime_encodings.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.mime;
import gslib.mime.quotedprintable;
import gslib.mime.encodedword;
import gslib.mime.types;

fn main() {
    // Quoted-printable: UTF-8 bytes as =XX, the line end kept.
    let body = "Grüße aus München: 5 € each.\r\n";
    var qp: u8[>..] = [];
    quotedprintable::encode_all(qp, body);
    print("qp:      ", qp[..qp.len - 2]);
    var back: u8[>..] = [];
    var e = quotedprintable::decode_all(back, qp);
    print("decoded: ", back[..back.len - 2], " (same bytes ", e == 0 && back == body, ")");
    var msg: u8[>..] = [];
    back.clear();
    e = quotedprintable::decode_all(back, "bad \x01 byte", msg);
    print("a control byte: ", msg);

    // Encoded-words: decode a header as it arrives, encode one to send.
    var out: u8[>..] = [];
    e = mime::decode_header(out, "=?UTF-8?Q?Andr=C3=A9?= <andre@example.com>");
    print("From:    ", out, " (ok ", e == mime::OK, ")");
    out.clear();
    e = mime::decode_header(out, "=?ISO-8859-1?Q?Caf=E9_?=\r\n =?UTF-8?B?bWVldGluZw==?= today");
    print("Subject: ", out);
    print("encode:  ", mime::encode_word(mime::Q_ENCODING, "UTF-8", "Café ¡ya!"));
    print("encode:  ", mime::encode_word(mime::B_ENCODING, "UTF-8", "日本語"));
    // A charset gslib does not know is an error (decode_header_charset
    // takes a block that converts it).
    out.clear();
    e = mime::decode_header(out, "=?KOI8-R?Q?=F0=D2=C9=D7=C5=D4?=");
    print("KOI8-R:  ", mime::error_text(e));

    // Media types: type and parameter names lower-cased, values unquoted.
    let mt = mime::parse_media_type("Text/HTML; Charset=\"UTF-8\"; format=flowed");
    print("type ", mt.typ, ", charset ", mime::get_or(mt, "charset"), ", format ", mime::get_or(mt, "format"));
    // RFC 2231: a file name in pieces, in UTF-8 with percent escapes.
    let cd = mime::parse_media_type("attachment; filename*0*=UTF-8''Gr%C3%BC%C3%9Fe%20aus; filename*1=\" Berlin.pdf\"");
    print(cd.typ, ", filename ", mime::get_or(cd, "filename"));
    print("\"text/\": ", mime::error_text(mime::parse_media_type("text/").err));
    // Writing: quoted where needed, RFC 2231 where not ASCII.
    print(mime::format_media_type("multipart/form-data", [mime::KV { key: "boundary", value: "a b;c" }]));
    print(mime::format_media_type("attachment", [mime::KV { key: "filename", value: "Grüße.pdf" }]));

    // A type for a file name, as a web server picks Content-Type.
    for ext in [".html", ".PNG", ".json", ".nosuchext"] {
        var t = mime::type_by_extension(ext);
        if t.len == 0 { t = "application/octet-stream"; }   // the usual fallback
        print(ext, " -> ", t);
    }
    mime::add_extension_type(".goose", "text/x-goose");
    print(".goose -> ", mime::type_by_extension(".goose"));
}
