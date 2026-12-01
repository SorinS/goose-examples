// MIME multipart: write a form upload (multipart/form-data), then read it.
//
// The client side appends parts to a body builder: text fields, and a
// file with its own name and type; `form_data_content_type` gives the
// Content-Type header, boundary included. The server side takes the
// boundary from that header (`mime::parse_media_type`), feeds the body to
// a `multipart::Reader` as it arrives (here in 64-byte pieces, as a
// socket would deliver it), and reads it into a `Form` it can query.
//
//   goose run 08-gslib-tour/22_mime_multipart.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.mime;
import gslib.mime.textproto;
import gslib.mime.multipart;
import gslib.mime.formdata;

fn main() {
    // --- The client ------------------------------------------------------
    var w = multipart::new_writer();
    var body: u8[>..] = [];
    multipart::write_field(w, body, "title", "Holiday in Zürich");
    multipart::write_field(w, body, "tag", "lake");
    multipart::write_field(w, body, "tag", "mountains");
    multipart::create_part(w, body, [
        mime::KV { key: "Content-Disposition", value: multipart::file_content_disposition("notes", "notes.txt") },
        mime::KV { key: "Content-Type", value: "text/plain" },
    ]);
    body.append("first line\nsecond line\n");
    multipart::close(w, body);
    let ct = multipart::form_data_content_type(w);
    print("Content-Type: ", ct[..30], "...; body ", body.len, " bytes");

    // --- The server ------------------------------------------------------
    let mt = mime::parse_media_type(ct);
    guard mt.err == mime::OK && mt.typ == "multipart/form-data" else { abort("not a form"); }
    var mr = multipart::Reader { .. };
    multipart::init(mr, mime::get_or(mt, "boundary"));
    var f = multipart::Form { .. };
    multipart::form_init(f, 1 << 20);           // keep files up to 1 MiB in memory

    var p: i64 = 0;
    var rc = multipart::NEED_MORE;
    while rc == multipart::NEED_MORE {
        let n = min(64, body.len - p);
        multipart::feed(mr, body[p..p + n]);
        p += n;
        if p == body.len { multipart::finish(mr); }
        rc = multipart::read_form(mr, f);
    }
    guard rc == 0 else { abort(mime::error_text(rc)); }

    let title, has = multipart::form_value(f, "title");
    print("title: ", title);
    var tags: u8[>..] = [];
    multipart::each_form_value(f, "tag") { format(tags, " ", it); };
    print("tags:", tags);

    let i = multipart::form_file(f, "notes");
    guard i >= 0 else { abort("no file"); }
    var data: u8[>..] = [];
    guard multipart::file_content(f, i, data) else { abort("cannot read the file"); }
    print("file ", multipart::file_filename(f, i), " (", multipart::file_header_get(f, i, "Content-Type"), "), ",
          multipart::file_size(f, i), " bytes, lines: ", split(trim(data), '\n').len);
}
