// Kerberos offline: a keytab made from a password, and an AS-REQ in DER.
//
// A service proves itself to Kerberos with a keytab: its long-term keys,
// one per encryption type and key version (kvno), in MIT's binary file
// format. Each key is string-to-key(password, salt), the salt being the
// realm and the name's parts, so a keytab can be made from the password
// alone, as `ktutil addent -password` does. Here the result is compared
// byte for byte with a keytab MIT's ktutil wrote (go-krb5's test data,
// kept in gslib's krb5/test/vectors/files.txt), then read back and listed
// as `klist -k` shows it. Kerberos messages are ASN.1 DER (RFC 4120); an
// AS-REQ, the first message of a login, is built from a struct and comes
// out as MIT's own encoder test writes it, then decodes to the same fields.
//
//   goose run 08-gslib-tour/59_kerberos_messages.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.krb5;
import gslib.krb5.krb5_crypto;
import gslib.krb5.messages;
import gslib.krb5.keytab;
import gslib.encoding.hex;

// The first two entries of MIT's keytab for testuser1@TEST.GOKRB5,
// password "passwordvalue", kvno 1: aes128 and aes256.
let MIT_KEYTAB = "05020000003b0001000b544553542e474f4b52423500097465737475736572310000000159beb1d80100110010698c4df8e9f60e7eea5a21bf4526ad25000000010000004b0001000b544553542e474f4b52423500097465737475736572310000000159beb1d80100120020bbdc430aab7e2d4622a0b6951481453b0962e9db8e2f168942ad175cda6d9de900000001";

// MIT's krb5 encoder test: an AS-REQ with only the server set.
let MIT_AS_REQ = "6a693067a103020105a20302010aa45b3059a007030500fedcba90a2101b0e415448454e412e4d49542e454455a31a3018a003020101a111300f1b066866747361691b056578747261a511180f31393934303631303036303331375aa70302012aa8083006020100020101";

fn main() {
    let etypes: i32[2] = [krb5::ETYPE_AES128_CTS_HMAC_SHA1_96, krb5::ETYPE_AES256_CTS_HMAC_SHA1_96];
    let kt, e = krb5::keytab_entries_from_password(krb5::NT_PRINCIPAL, "testuser1", "TEST.GOKRB5", "passwordvalue", 1, etypes,
                                                   0x59beb1d8);
    guard e == krb5::OK else { print("keytab: ", krb5::error_text(e)); exit(1); }
    var file: u8[>..] = [];
    krb5::keytab_encode(file, kt);
    print("keytab: ", file.len, " bytes, as MIT's ktutil wrote them: ", hex::to_str(file) == MIT_KEYTAB);

    let back, pe = krb5::keytab_parse(file);
    guard pe == krb5::OK else { print("keytab_parse: ", krb5::error_text(pe)); exit(1); }
    print("KVNO Principal");
    for en in back {
        print("   ", en.kvno, " ", krb5::principal_string(en.name, en.realm), " (", krb5::etype_name(en.key.etype), ") ",
              hex::to_str(en.key.value));
    }
    let k, kv, ke = krb5::keytab_key(back, "testuser1", "TEST.GOKRB5", krb5::ETYPE_AES256_CTS_HMAC_SHA1_96, 0);
    print("aes256 key for the latest kvno: ", krb5::error_text(ke), ", kvno ", kv);
    let x, xv, xe = krb5::keytab_key(back, "testuser1", "TEST.GOKRB5", krb5::ETYPE_AES256_CTS_HMAC_SHA1_96, 7);
    print("kvno 7: ", krb5::error_text(xe));

    // The AS-REQ: options, realm, server, till, nonce, encryption types.
    let body = krb5::KdcReqBody {
        kdc_options:   0xfedcba90, has_cname: false, cname: krb5::no_principal(), realm: "ATHENA.MIT.EDU",
        has_sname:     true, sname: krb5::principal_name(krb5::NT_PRINCIPAL, "hftsai/extra"), has_from: false, from: 0,
        till:          771228197, has_rtime: false, rtime: 0, nonce: 42, etypes: [0, 1], has_addresses: false, addresses: [],
        has_enc_authz: false, enc_authz: krb5::no_enc_data(), has_tickets: false, tickets: [],
    };
    let req = krb5::KdcReq { msg_type: krb5::MSG_AS_REQ, has_padata: false, padata: [], body: copy(body) };
    var der: u8[>..] = [];
    krb5::encode_kdc_req(der, req);
    print("AS-REQ ", der.len, " bytes: ", hex::to_str(der[..24]), "...");
    print("  as MIT's encoder test (krb5/test/vectors/mit_encodings.txt): ", hex::to_str(der) == MIT_AS_REQ);
    let r, de = krb5::decode_kdc_req(der);
    guard de == krb5::OK else { print("decode: ", krb5::error_text(de)); exit(1); }
    print("  decoded: message type ", r.msg_type, ", server ", krb5::principal_string(r.body.sname.name, r.body.realm), ", nonce ",
          r.body.nonce, ", ", r.body.etypes.len, " etypes");
    let cut, ce = krb5::decode_kdc_req(der[..50]);
    print("  cut short: ", krb5::error_text(ce));
}
