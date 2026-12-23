---
paths:
  - "**/tools/archive-build.ps1"
  - "**/CHANGELOG.md"
  - "**/export_presets.cfg"
---
# Making a build that goes out

Long version: [`docs/workflow.md`](../../docs/workflow.md). Read the section an entry points at before editing that code.

**A build that goes OUT is made by `tools/archive-build.ps1`** (#1027, #1060), never exported by hand. It refuses a dirty tree, exports the one `Windows Desktop` preset, zips it, **pushes it to itch with `butler`**, **tags `v<version>` at the commit it was built from**, and last **announces the version into the intake Worker's `release` row**. **That order is load-bearing:** each prefix fails safe. `-NoUpload` skips itch and the announce; `-NoPush` skips only pushing the git tag. It **refuses a version `CHANGELOG.md` has no `## v<version>` heading for** (#1075): that ledger SHIPS (the one non-resource in `include_filter`) and feeds the what's-new card through `ReleaseNotes`. An entry arrives by an unlabelled RELEASE PR, merged last, headed with the version main will be at once it merges, whose player lines are the dev's prose (procedure at the top of `CHANGELOG.md`). → `docs/workflow.md` → *Every merge bumps the version*
