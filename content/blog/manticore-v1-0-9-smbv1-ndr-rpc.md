---
title: "Manticore v1.0.9: Complete working SMBv1, NDR 2.0, and a bit of RPC"
date: 2026-06-09T12:46:25Z
description: "The biggest Manticore release so far: a complete, working SMBv1 client after a deep wire-format overhaul, a native Kerberos client with AS-REP roasting, CNG/BCrypt key export, a new NDR engine, the beginnings of DCE/RPC, and a long list of hardening fixes."
author: "Remi GASCOU (Podalirius)"
tags: ["manticore", "release", "smb", "kerberos", "ndr", "rpc", "cryptography"]
draft: false
---

Manticore is a Go library of offensive and defensive security primitives developed by The Manticore Project. It is the foundation that the project's tools build on: LDAP, NTLM, Kerberos, SMB, cryptography, and the various Windows wire formats that show up during Active Directory assessments. Each release pushes one or more of those primitives from "parses on a good day" to "actually works against a real server."

v1.0.9 is by a wide margin the largest release so far. The headline is a complete, working SMBv1 client, but it also brings a native Kerberos client with AS-REP roasting, Windows CNG/BCrypt key export, a brand-new NDR engine, the first DCE/RPC interfaces, and a steady stream of hardening fixes against malformed, attacker-controlled input. This post groups the changes into themes rather than walking through the hundreds of individual pull requests behind it.

## SMBv1: from structures to a working client

The bulk of this release is SMBv1. Manticore already had structures for most SMB 1.0 commands, but a structure that compiles is not the same as one that survives contact with a real server. The recurring defect was endianness. A long sequence of fixes corrected little-endian versus big-endian marshalling across nearly the entire command set: file-I/O parameters, `WriteAndx`, `ReadAndx`, the `Find` family, `Transaction`/`Transaction2`, `NtTransact`, the locking commands, FIDs, sequence numbers, and more. SMB is a little-endian protocol, and a single field marshalled in the wrong byte order is enough to make a server reject the whole message. Alongside the endianness work, several time fields were corrected to the 4-byte UTIME or 2-byte DOS-time encodings the protocol actually expects rather than 8-byte FILETIME, and missing reserved fields and buffer-format discriminator bytes were added so that requests match the wire layout exactly.

On top of the corrected structures, the release adds the client logic that ties them together: tree-ID tracking, session registration and reuse, file open/read/write paths with correct 64-bit offset handling, directory enumeration via `TRANS2_FIND_FIRST2`/`FIND_NEXT2`, byte-range locking, seek, rename, hard links, multi-message Transaction2 reassembly and fragmentation, AndX-chain following, SMB message signing, and the basic file-management and teardown operations needed to avoid leaking sessions and trees. The full QUERY/SET/FIND information levels were implemented, the obsolete and reserved command stubs were filled in for completeness, and session setup was fixed to negotiate correctly against signing-required servers. The result is a client you can actually point at a target and use.

This matters because SMBv1, however deprecated, is still present in real environments such as legacy file servers, embedded devices, and printers. A correct, dependency-free implementation lets tooling speak to those hosts for enumeration, file access, and protocol-level testing without relying on the host OS stack.

## Kerberos: a native client and AS-REP roasting

This release introduces a native Kerberos client with AS-REP roasting, contributed by [@0xbbuddha](https://github.com/0xbbuddha), built without any external Kerberos library. Implementing Kerberos directly means getting the cryptography and ASN.1 exactly right, and a series of fixes did just that: correct RC4-HMAC key usage (including the RFC 4757 errata around usage 9, and little-endian `uint32` message-type encoding), proper ASN.1 GeneralString encoding, an AP-REQ ticket double-wrapping fix, and reply-nonce verification in AS-REP and TGS-REP (important for both correctness and security). The Kerberos code was promoted to a v5 module, the KDC options were refactored into per-message builders with AD-client flags, and raw service-ticket bytes are now exposed from `GetTGS`.

A native, auditable Kerberos implementation removes a heavy dependency and gives the project precise control over the wire format. AS-REP roasting (requesting AS-REPs for accounts that do not require pre-authentication and cracking the returned encrypted blob offline) is a common technique in Active Directory assessments, and having it built directly on Manticore's own primitives keeps the whole attack path in one library.

## Cryptography: CNG/BCrypt key export and certificate hardening

On the cryptography side, the Windows CNG/BCrypt key types gained fingerprint functions and `ExportPEM`/`ExportDER` methods for RSA keys, with follow-up fixes for an integer overflow in the DER path and proper handling of `asn1.Marshal` errors (the latter via the project's first contributions from [@Copilot](https://github.com/Copilot)). The X509 certificate getters were reworked to return errors instead of swallowing them, and a nil-public-key bug in `NewX509Certificate()` was fixed. A new FEK key-material type was added for `KEY_USAGE_FEK`. Being able to export keys backed by CNG/BCrypt into standard PEM/DER, and to fingerprint them, is the kind of plumbing that credential-handling and certificate-abuse tooling depends on.

## NDR 2.0 and the beginnings of DCE/RPC

The release also lays the groundwork for DCE/RPC. It adds a generic NDR marshalling engine driven by struct tags, then hardens and extends it: correct `BOOL` encoding, honored `align=N` tags, hoisting of embedded conformant arrays, conformant arrays of arbitrary element types, embedded `[ref]` pointers, discriminated unions via declarative switch/case tags, correct referent ordering, alignment of array size determinants, and a guard against unbounded allocation from attacker-controlled array counts. On top of NDR sits the DCE/RPC stack: transport over SMB named pipes (`ncacn_np`), a `Client.Invoke` path wired to NDR, the connectionless (v4) and connection-oriented (v5) protocol versions, shared MS-DTYP base types, and a growing set of interfaces: `srvsvc`, `lsarpc`, SAMR, EFSR, `svcctl`, and `winreg`. A new `idlgen` tool parses MIDL `.idl` files (including pulling them straight from the MS Open Specs Full IDL pages) and generates the Go skeletons, making new interfaces far cheaper to add. DCE/RPC underpins much of remote Windows administration as well as many lateral-movement and post-exploitation techniques, so a native NDR/RPC stack gives future tooling a lot to build on.

## Hardening against malformed input

Throughout the release, a steady stream of fixes addressed crashes on attacker-controlled or malformed input: out-of-bounds and slice-bounds panics, nil-pointer panics, unbounded allocations, and silent error-swallowing across LLMNR, SMB, NTLMv2, the KeyCredentialLink structures, and the LDAP helpers. NTLMv2 also saw its crypto primitives corrected (HMAC construction and a missing timestamp) and target-info helpers added, again with contributions from [@0xbbuddha](https://github.com/0xbbuddha). Code that parses untrusted bytes is exactly the code that must not panic, so this hardening is as important as the new features: a library that crashes on a malformed response is not usable as the base of a long-running tool.

A warm welcome to the new contributors in this release, [@0xbbuddha](https://github.com/0xbbuddha) and [@Copilot](https://github.com/Copilot).

## References

- [v1.0.9 release page](https://github.com/TheManticoreProject/Manticore/releases/tag/v1.0.9)
- [Full changelog (v1.0.8...v1.0.9)](https://github.com/TheManticoreProject/Manticore/compare/v1.0.8...v1.0.9)
- [Manticore library](https://github.com/TheManticoreProject/Manticore)
