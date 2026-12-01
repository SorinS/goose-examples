// PKCS#11: the templates and mechanisms a program hands an HSM.
//
// PKCS#11 (Cryptoki) is the C API of HSMs, smart cards and SoftHSM. The
// keys stay in the token; the program names what it wants with a template,
// a list of (attribute, value) pairs: the class and type of key, its size,
// what it may be used for, and whether it may ever leave the token
// (CKA_SENSITIVE, CKA_EXTRACTABLE). Operations take a mechanism, a
// CKM_ number with parameters (GCM's IV and tag size, PSS's hash). Every
// call answers with a CK_RV. gslib builds and reads all of these in
// Goose; the module itself is a shared library loaded at run time
// (`pkcs11::new(path)`, or `p11::open_module` for the higher layer), such
// as SoftHSM's libsofthsm2.so. Without one, this shows what goes in.
//
//   goose run 08-gslib-tour/70_pkcs11_templates.goose
import std;
import gslib from "SorinS/gslib@v0.9.8";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.pkcs11;
import gslib.encoding.hex;

// Each attribute of a template (a get_attribute_value result reads the same way).
fn show(what: const u8[:], t: const u8[:]) {
    print(what, ":");
    pkcs11::each_attr(t) { kind, v, ok =>
        var line: u8[>..] = [];
        format(line, "  ", pkcs11::cka_name(kind), " = ");
        if kind == pkcs11::CKA_CLASS { line.append(pkcs11::cko_name(pkcs11::as_ulong(v))); }
        else if kind == pkcs11::CKA_KEY_TYPE { line.append(pkcs11::ckk_name(pkcs11::as_ulong(v))); }
        else if kind == pkcs11::CKA_VALUE_LEN { format(line, pkcs11::as_ulong(v)); }
        else if kind == pkcs11::CKA_EC_PARAMS { format(line, hex::to_str(v), " (the OID of P-256, in DER)"); }
        else if v.len == 1 { format(line, pkcs11::as_bool(v)); }
        else { format(line, "\"", v, "\""); }
        print(line);
    };
}

fn main() {
    // An AES-256 key kept on the token, for encryption only, never read out.
    var aes: u8[>..] = [];
    pkcs11::attr(aes, pkcs11::CKA_CLASS, pkcs11::CKO_SECRET_KEY);
    pkcs11::attr(aes, pkcs11::CKA_KEY_TYPE, pkcs11::CKK_AES);
    pkcs11::attr(aes, pkcs11::CKA_VALUE_LEN, 32);
    pkcs11::attr(aes, pkcs11::CKA_TOKEN, true);
    pkcs11::attr(aes, pkcs11::CKA_SENSITIVE, true);
    pkcs11::attr(aes, pkcs11::CKA_EXTRACTABLE, false);
    pkcs11::attr(aes, pkcs11::CKA_ENCRYPT, true);
    pkcs11::attr(aes, pkcs11::CKA_DECRYPT, true);
    pkcs11::attr(aes, pkcs11::CKA_LABEL, "backup key");
    show("C_GenerateKey with CKM_AES_KEY_GEN", aes);

    // An EC key pair: two templates, one for each half. (The name tables
    // keep PKCS#11 2.x's names where two share a number: CKA_EC_PARAMS
    // prints as CKA_ECDSA_PARAMS, CKM_EC_KEY_PAIR_GEN as CKM_ECDSA_KEY_PAIR_GEN.)
    var public: u8[>..] = [];
    pkcs11::attr(public, pkcs11::CKA_EC_PARAMS, pkcs11::EC_PARAMS_P256);
    pkcs11::attr(public, pkcs11::CKA_VERIFY, true);
    pkcs11::attr(public, pkcs11::CKA_ID, "sig-1");
    var private: u8[>..] = [];
    pkcs11::attr(private, pkcs11::CKA_SIGN, true);
    pkcs11::attr(private, pkcs11::CKA_SENSITIVE, true);
    pkcs11::attr(private, pkcs11::CKA_ID, "sig-1");
    show("C_GenerateKeyPair with CKM_EC_KEY_PAIR_GEN, public", public);
    show("  private", private);
    let id, okid = pkcs11::attr_value(private, pkcs11::CKA_ID);
    print("read back from the template: CKA_ID \"", id, "\"");

    // Mechanisms are numbers, some with parameters.
    for m in [pkcs11::CKM_AES_KEY_GEN, pkcs11::CKM_AES_GCM, pkcs11::CKM_EC_KEY_PAIR_GEN, pkcs11::CKM_ECDSA_SHA256,
              pkcs11::CKM_SHA256_RSA_PKCS_PSS, pkcs11::CKM_EDDSA] {
        var line: u8[>..] = [];
        format(line, "  0x");
        format_uint(line, m, 16, 8, '0');
        print(line, " ", pkcs11::ckm_name(m));
    }
    let gcm = pkcs11::mechanism_gcm(pkcs11::CKM_AES_GCM, "twelve bytes", "header", 128);
    // (packed for the C side: the CKM_ number, then CK_GCM_PARAMS' fields)
    print("CKM_AES_GCM with a 12-byte IV, AAD and a 128-bit tag: ", gcm.len, " bytes to pass to C_EncryptInit");

    // Results, and a module that is not there.
    print(pkcs11::error_text(pkcs11::CKR_OK));
    print(pkcs11::error_text(pkcs11::CKR_PIN_INCORRECT));
    let c, loaded = pkcs11::new("/no/such/dir/libsofthsm2.so");
    print("module loaded: ", loaded);
}
