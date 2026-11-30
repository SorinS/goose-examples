// Mail: a MIME message composed, then DKIM-signed with Ed25519 and verified.
//
// `mail::Msg` collects the parts of a message and `mail::write` lays them
// out as MIME: multipart/mixed around the attachment, multipart/
// alternative around the text and HTML versions, headers encoded where
// they are not ASCII. The Date, Message-ID and boundary are normally made
// fresh; fixing them keeps the output the same each run. DKIM (RFC 6376)
// lets the sending domain sign chosen header fields and a hash of the
// body; a receiver fetches the public key from DNS (here a callback hands
// over the TXT record) and checks it, so a body changed in transit fails.
// The key is RFC 8463's Ed25519 test key, whose published record is
// checked, and RFC 8463 Appendix A's signed message verifies with it.
//
//   goose run 08-gslib-tour/60_mail_dkim.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.5";
import gslib.mail;
import gslib.mail.message;
import gslib.mail.dkim;

let SEED = "nWGxne/9WmC6hEr0kuwsxERJxWl7MmkZcDusAxyuf2A=";  // RFC 8463 A.2; never sign real mail with it
let RECORD = "v=DKIM1; k=ed25519; p=11qYAYKxCrfVS/7TyWQHOg7hcvPapiMlrwIaaPcHURo=";

// RFC 8463 Appendix A.3's message with its Ed25519 signature (the RSA one left out).
let RFC_MSG = "DKIM-Signature: v=1; a=ed25519-sha256; c=relaxed/relaxed;\r\n d=football.example.com; i=@football.example.com;\r\n q=dns/txt; s=brisbane; t=1528637909; h=from : to :\r\n subject : date : message-id : from : subject : date;\r\n bh=2jUSOH9NhtVGCQWNr9BrIAPreKQjO6Sn7XIkfJVOzv8=;\r\n b=/gCrinpcQOoIfuHNQIbq4pgh9kyIK3AQUdt9OdqQehSwhEIug4D11Bus\r\n Fa3bT3FY5OsU7ZbnKELq+eXdp1Q1Dw==\r\nFrom: Joe SixPack <joe@football.example.com>\r\nTo: Suzie Q <suzie@shopping.example.net>\r\nSubject: Is dinner ready?\r\nDate: Fri, 11 Jul 2003 21:00:37 -0700 (PDT)\r\nMessage-ID: <20030712040037.46341.5F8J@football.example.com>\r\n\r\nHi.\r\n\r\nWe lost the game.  Are you hungry yet?\r\n\r\nJoe.\r\n";

fn must(what: const u8[:], rc: i64) {
    guard rc == mail::OK else { print(what, ": ", mail::error_text(rc)); exit(1); }
}

// Verifies a signed message, the key record looked up by domain and selector.
fn verify(signed: const u8[:]) {
    var res: dkim::Result[>..] = [];
    let e = dkim::verify(signed, res) { domain, selector, rec =>
        if domain == "football.example.com" && selector == "brisbane" { rec.append(RECORD); }
    };
    if res.len == 0 { print("  ", mail::error_text(e)); }
    for r in res {
        var line: u8[>..] = [];
        dkim::result_text(r, line);
        print("  ", line);
    }
}

fn main() {
    var m = mail::Msg { .. };
    must("from", mail::set_from(m, "Joe SixPack <joe@football.example.com>"));
    must("to", mail::add_to(m, "Suzie Q <suzie@shopping.example.net>"));
    must("subject", mail::set_subject(m, "Dinner menu ☕"));
    mail::set_date(m, 1800000000);
    must("id", mail::set_message_id(m, "menu-1@football.example.com"));
    must("boundary", mail::set_boundary(m, "example"));
    must("text", mail::set_body(m, mail::TEXT_PLAIN, "Menu attached.\n"));
    must("html", mail::add_alternative(m, mail::TEXT_HTML, "<p>Menu <b>attached</b>.</p>\n"));
    must("attach", mail::attach(m, "menu.txt", "soup\nbread\n", "text/plain"));

    let key, ke = dkim::parse_key(SEED);
    must("key", ke);
    var rec: u8[>..] = [];
    must("record", dkim::key_record(key, rec));
    print("brisbane._domainkey TXT: ", rec, "\n  RFC 8463 A.2: ", rec == RECORD);
    var o = dkim::SignOptions { timestamp: 1800000000, .. };
    o.domain.append("football.example.com");
    o.selector.append("brisbane");
    var signed: u8[>..] = [];
    must("sign", dkim::sign_msg(m, key, o, signed));
    var text: u8[>..] = [];  // printed without the CRs of its CRLF line ends
    for c in signed { if c != '\r' { text.push(c); } }
    print(text);
    print("verified:");
    verify(signed);

    var changed: u8[>..] = [];
    changed.append(signed);
    changed[find(changed, "Menu attached.") + 13] = '!';
    print("with \"Menu attached.\" changed to \"Menu attached!\":");
    verify(changed);
    print("RFC 8463 Appendix A's message:");
    verify(RFC_MSG);
}
