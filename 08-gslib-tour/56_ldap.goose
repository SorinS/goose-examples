// LDAP offline: distinguished names, search filters, and a SearchRequest in BER.
//
// LDAP names an entry by a DN (RFC 4514), a path written leaf first:
// "cn=..., ou=..., dc=example, dc=com". Values with commas or plus signs
// must be escaped, so a DN is built with `escape_dn_value`, never pasted
// together, and compared as directories do, types and usually values
// without regard to case. A search names a base DN, a scope and a filter
// in RFC 4515's prefix notation; on the wire the filter, like the whole
// message, is ASN.1 BER. A user's input put into a filter goes through
// `escape_filter` so its `*` and `)` stay text. The request the client
// writes here is byte for byte what Go's go-ldap writes (gslib checks
// against it), and is read back apart with goose-crypto's asn1, as a server
// would.
//
//   goose run 08-gslib-tour/56_ldap.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import crypto.asn1;
import gslib.encoding.hex;
import gslib.net.ldap;
import gslib.net.ldap.dn;
import gslib.net.ldap.filter;
import gslib.net.ldap.conn;

fn parsed(s: const u8[:]) -> ldap::Dn {
    let d, ok = ldap::parse_dn(s);
    guard ok else { print("not a DN: ", s, ": ", ldap::dn_error(s)); exit(1); }
    return d;
}

fn main() {
    // A DN, its escapes undone, then in normal form.
    let d = parsed("CN=Smith\\, John+uid=jsmith, OU=R\\2BD , DC=example,DC=com");
    print(d.rdns, " RDNs; first value \"", ldap::ava_value(d, d.avas[0]), "\"; normal form ", ldap::dn_string(d));
    var built: u8[>..] = [];
    format(built, "cn=", ldap::escape_dn_value(" #1 Fan, \"Joe\" "), ",ou=People,dc=example,dc=com");
    print("built safely: ", built);
    let x = parsed("uid=alice,ou=People,dc=example,dc=com");
    let y = parsed("UID=Alice, OU=people, DC=Example, DC=COM");
    let base = parsed("dc=example,dc=com");
    print("equal ", ldap::dn_equal(x, y), ", equal ignoring case ", ldap::dn_equal_fold(x, y),
          ", under dc=example,dc=com ", ldap::dn_ancestor_of(base, x));
    print("refused \"cn=a,\": ", ldap::dn_error("cn=a,"));

    // Filters: text to BER and back.
    for f in ["(cn=alice)", "(&(objectClass=person)(|(cn=Ali*)(mail=*@example.com))(!(employeeType=contractor)))"] {
        let ber, ok = ldap::compile(f);
        let back, okb = ldap::decompile(ber);
        print(f, "\n  ", ber.len, " bytes of BER, ", hex::to_str(ber[..min(ber.len, 16)]), if ber.len > 16 { "..." } else { "" },
              ", back to text: ", okb && back == f);
    }
    var safe: u8[>..] = [];
    format(safe, "(cn=", ldap::escape_filter("*)(uid=*"), ")");
    print("a user's \"*)(uid=*\" escaped: ", safe);
    var out: u8[>..] = [];
    var err: u8[>..] = [];
    guard !ldap::compile_filter("(cn=alice", out, err) else { print("an unclosed filter was taken"); exit(1); }
    print("refused \"(cn=alice\": ", err);

    // A client's SearchRequest: message 1, the whole subtree, every entry.
    var c = ldap::client();
    var wire: u8[>..] = [];
    let id = ldap::search(c, "dc=example,dc=com", ldap::SCOPE_SUB, "(objectClass=*)", "", wire);
    guard id > 0 else { print(ldap::conn_error(c)); exit(1); }
    print("SearchRequest ", hex::to_str(wire));
    print("  as go-ldap writes it (gslib's net/ldap/test/vectors/goldap.txt): ",
          hex::to_str(wire) == "30360201016331041164633d6578616d706c652c64633d636f6d0a01020a0100020100020100010100870b6f626a656374436c6173733000");

    // Read back: LDAPMessage ::= SEQUENCE { messageID, protocolOp, ... }.
    let t, ok = asn1::parse(wire, true);
    let msg, okm = asn1::children(wire, t, true);
    let mid, oki = asn1::read_i64(wire, msg[0], asn1::INTEGER, true);
    let parts, okp = asn1::children(wire, msg[1], true);
    guard ok && okm && oki && okp && msg[1].tag == ldap::OP_SEARCH_REQUEST else { print("not a SearchRequest"); exit(1); }
    let scope, oks = asn1::read_i64(wire, parts[1], asn1::ENUMERATED, true);
    let filter, okf = ldap::decompile(wire[parts[6].start..parts[6].end]);
    print("  message ", mid, ", base ", ldap::bytes(wire, parts[0]), ", scope ", scope, " (subtree), filter ", filter);
}
