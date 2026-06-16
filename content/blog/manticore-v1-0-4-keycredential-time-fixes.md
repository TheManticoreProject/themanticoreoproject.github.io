---
title: "Manticore v1.0.4: Minor bug fixes on Windows KeyCredential time functions"
date: 2025-10-29T10:58:34Z
description: "A small maintenance release for the Manticore Go library, fixing minor bugs in the Windows KeyCredential time functions."
author: "Remi GASCOU (Podalirius)"
tags: ["manticore", "release", "keycredential", "windows", "bugfix"]
draft: false
---

Manticore is the Go library of offensive and defensive security primitives that underpins the tools of The Manticore Project. This release, **v1.0.4**, is a small maintenance update: there are no new features, just a focused round of bug fixes in the Windows KeyCredential time handling.

## KeyCredential time functions

KeyCredential blobs (the `msDS-KeyCredentialLink` attribute used by Windows Hello for Business and shadow-credentials tooling) carry timestamps such as the key creation and last-update times. Getting these conversions right matters, since an off-by-one or misencoded timestamp can produce a blob that the directory rejects, or one that misrepresents when a key was created.

In v1.0.4 I fixed minor bugs in those time functions in a single change ([Improve utils](https://github.com/TheManticoreProject/Manticore/pull/33)). The fixes correct the timestamp handling for code that builds or parses KeyCredential structures with Manticore.

If you are already on v1.0.3, there are no breaking changes in this release.

## References

- [v1.0.4 release page](https://github.com/TheManticoreProject/Manticore/releases/tag/v1.0.4)
- [Full changelog (v1.0.3...v1.0.4)](https://github.com/TheManticoreProject/Manticore/compare/v1.0.3...v1.0.4)
- [Manticore repository](https://github.com/TheManticoreProject/Manticore)
