// TPM 2.0: policy digests and a quote, computed and checked with no TPM.
//
// A TPM object can carry an authPolicy: a hash chain of the assertions
// that must hold before the TPM lets anyone use it ("these PCRs have these
// values", "the caller knows the PIN", "only for Unseal"). Each assertion
// extends the digest as H(old || command code || its arguments), so the
// policy is fixed before the object exists, and software can compute it
// as a TPM's trial session would; PolicyOR joins alternatives. A quote is
// the other direction: the TPM signs its PCRs and a verifier's nonce with
// an attestation key, and the verifier checks it anywhere. Talking to a
// real TPM (`tpm2::open`) needs /dev/tpmrm0 or swtpm; the quote here is
// one swtpm made, and the policy digests are checked against swtpm's and
// the TCG's values from gslib's tests.
//
//   goose run 08-gslib-tour/69_tpm2_policy.goose
import std;
import gslib from "SorinS/gslib@v0.9.6";
import crypto from "SorinS/goose-crypto@v0.9.8";
import gslib.tpm2;
import gslib.tpm2.commands;
import gslib.tpm2.policy;
import gslib.tpm2.attest;
import gslib.encoding.hex;

// A quote by swtpm: its attestation key (P-256), the TPMS_ATTEST it signed
// for the nonce "quote nonce", the signature, and SHA-256 PCRs 0-7 and 23.
let AK_PUBLIC = "0023000b00050072000000100018000b000300100020c43898373f057b5ddc024232809bae93eb55fb216a162840ad005c6b4944d2f90020bbeb4bc8e273b731c4d0802a3e2ddf3d78bbc5543edc036d464795611368cda9";
let ATTEST = "ff54434780180022000b6a0ca6692ff20afce74d1eb74681abe97155bf0d95f3a5973a4d319cfa4958ac000b71756f7465206e6f6e636500000000000566e9b9a335850578195101caeea127b2bbf54e00000002000b03ff00800004030300000020ab426cdf75ba8942445d4347d817a7689544817a02b70cce2705903ba603bfc2";
let SIGNATURE = "0018000b00207b11fb91201bf60666ab19ee43ef194fae9ef7a3812650d162351d58f4544c6c00205435d68c7cc0cdcf421d7e0daeae053e22d547d904899b08ecca95c9b72e6ec2";
let PCR23 = "716493a30fc57a0211b07425e22b7dcff0526e70dc613cc68bcdf57b616d3d40";

fn main() {
    // The TCG's EK policy: PolicySecret of the endorsement hierarchy.
    var ek = tpm2::policy(tpm2::ALG_SHA256);
    tpm2::policy_secret(ek, tpm2::handle_name(tpm2::RH_ENDORSEMENT));
    print("EK policy        ", hex::to_str(ek.digest));
    print("  TCG EK profile: ", hex::to_str(ek.digest) == "837197674484b3f81a90cc8d46a5d724fd52d76e06520b64f2a1da1b331469aa");

    // Sealed to PCR 23 holding zeros, then also a PIN.
    let sel = [tpm2::PcrSel { hash: tpm2::ALG_SHA256, mask: 1 << 23 }];
    var zero: u8[..64][>..] = [];
    zero.push([]);
    for i in 32 { zero[0].push(0); }
    var seal = tpm2::policy();
    tpm2::policy_pcr(seal, sel, tpm2::pcr_digest(tpm2::ALG_SHA256, zero));
    print("PCR 23 = 0       ", hex::to_str(seal.digest));
    print("  swtpm's: ", hex::to_str(seal.digest) == "3c87a4b3fb85ebeea58c5fb36ac22d3f280cec27a9f6dd0fa23be9ce560deec8");
    tpm2::policy_auth_value(seal);
    print("  and a PIN      ", hex::to_str(seal.digest));

    // Or: the PIN alone, but only for Unseal.
    var pin = tpm2::policy();
    tpm2::policy_command_code(pin, tpm2::CC_Unseal);
    tpm2::policy_auth_value(pin);
    print("Unseal with PIN  ", hex::to_str(pin.digest));
    print("  swtpm's: ", hex::to_str(pin.digest) == "6ebf9cb1972ce3f9e641f7f3fe6454cf1c467cff2eb154a06d61abf7dce7a29c");
    var either = tpm2::policy();
    let branches = [seal.digest, pin.digest];
    guard tpm2::policy_or(either, branches) else { print("PolicyOR refused"); exit(1); }
    print("either one       ", hex::to_str(either.digest));

    // The quote: the AK's signature, the nonce, and the PCR values the
    // attester reports, against the digest the TPM signed.
    let pb, ok1 = tpm2::unhex(AK_PUBLIC);
    let ak, okp = tpm2::parse_public(pb);
    let sb, ok2 = tpm2::unhex(SIGNATURE);
    let sig, oks = tpm2::parse_signature(sb);
    let attest, ok3 = tpm2::unhex(ATTEST);
    guard ok1 && ok2 && ok3 && okp && oks else { print("bad quote data"); exit(1); }
    let qsel = [tpm2::PcrSel { hash: tpm2::ALG_SHA256, mask: 0x8000ff }, tpm2::PcrSel { hash: tpm2::ALG_SHA1, mask: 0x3 }];
    var values: u8[..64][>..] = [];         // in selection order: PCRs 0-7 and 23, then SHA-1 0 and 1
    for i in 11 {
        var v: u8[..64] = [];
        v.resize(if i < 9 { 32 } else { 20 }, 0);
        values.push(v);
    }
    let p23, ok4 = tpm2::unhex(PCR23);
    values[8].clear();
    values[8].append(p23);
    let a, e = tpm2::verify_quote(ak, attest, sig, "quote nonce", qsel, values);
    print("quote: ", tpm2::error_text(e), ", PCR digest ", hex::to_str(a.pcr_digest));
    values[8][0] ^= 1;
    let a2, e2 = tpm2::verify_quote(ak, attest, sig, "quote nonce", qsel, values);
    print("  with PCR 23 reported otherwise: ", tpm2::error_text(e2));
    values[8][0] ^= 1;
    let a3, e3 = tpm2::verify_quote(ak, attest, sig, "a fresh nonce", qsel, values);
    print("  replayed for another nonce: ", tpm2::error_text(e3));
}
