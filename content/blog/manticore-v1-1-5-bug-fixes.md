---
title: "Manticore v1.1.5: Bug fixes"
date: 2026-06-17T20:23:02Z
description: "A maintenance release hardening the LDAP and SMB clients: correct pass-the-hash on both stacks, a fixed timestamp overflow, several nil-pointer and error-propagation fixes, and configurable LDAPS certificate verification."
author: "Remi GASCOU (Podalirius)"
tags: ["manticore", "release", "ldap", "smb", "ntlm", "pass-the-hash", "bugfix"]
draft: false
---

Manticore is a Go library of offensive and defensive security primitives maintained by The Manticore Project. This release, v1.1.5, is a maintenance update with no new features: it is a round of bug fixes focused on the LDAP and SMB clients, following the RPC work that landed in v1.1.4. The fixes fall into a few categories.

## Pass-the-hash correctness on LDAP and SMB

Two of the fixes correct pass-the-hash, on both the LDAP and the SMB stacks. LDAP pass-the-hash now performs an NTLM hash bind rather than treating the hash as a password (#657), and SMB NTLM authentication now uses the NT hash for the pass-the-hash path (#679). In both cases the supplied hash was not being fed into the right step of the NTLM exchange, so authentication from a harvested hash failed where it should have succeeded. If you authenticate with NT hashes against either protocol, this is the release you want.

## LDAP client robustness

The bulk of this release hardens the LDAP client against edge cases and bad state:

- **Timestamp overflow.** `ConvertLDAPTimeStampToUnixTimeStamp` no longer overflows `int64` on large values (#663), which previously produced wrong times for far-future or sentinel timestamps.
- **Nil-pointer safety.** `Close` and `ReConnect` no longer panic when the session was never connected (#665), so cleanup paths are safe to call unconditionally.
- **Error propagation.** `GetAllCertificates` now propagates LDAP query errors instead of swallowing them (#661), and `GetAllDomains` requests the `dc` attribute so it can resolve the NetBIOS name correctly (#659).
- **DN parsing.** `DNWithBinary.Unmarshal` now allows colons inside a DN and validates the prefix (#671), fixing values that were previously rejected or mis-parsed.
- **RootDSE fetching.** `Query` fetches the RootDSE only when it actually needs to resolve naming-context placeholders (#667), avoiding an unnecessary round trip on every query.
- **DNS probing.** `GetDomainDNSServers` now bounds its DNS probe with a timeout and stops treating partial failures as fatal (#672), so a single unresponsive server no longer sinks the whole lookup.

## Configurable LDAPS verification and API cleanup

LDAPS TLS certificate verification is now configurable via `SetTLSSkipVerify` (#668), which matters when connecting to domain controllers that present self-signed or otherwise untrusted certificates, a common situation in lab and assessment environments.

The release also tidies the LDAP surface: a dead debug flag and the unreachable logging it gated in `Query` are removed (#669), and the documentation examples now use `NewSession` instead of the obsolete `InitSession` (#670), so copy-pasted snippets compile against the current API.

## References

- [Manticore v1.1.5 release](https://github.com/TheManticoreProject/Manticore/releases/tag/v1.1.5)
- [Full changelog (v1.1.4...v1.1.5)](https://github.com/TheManticoreProject/Manticore/compare/v1.1.4...v1.1.5)
- [Manticore library](https://github.com/TheManticoreProject/Manticore)
