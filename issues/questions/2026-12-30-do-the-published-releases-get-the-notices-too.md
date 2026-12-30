# Do the releases that are already published get the notices too?

**Kind:** design question — a decision about published downloads. Filed 2026-12-30.

## The question

The downloads up to v0.2.96 hold code by others without its notice
(`issues/fixed/2026-12-30-the-downloads-lack-the-notices-of-the-work-by-others-in-them.md`). They can still be downloaded:
`yo version install`, `install.sh --version` and projects with a `.yo-version` fetch them. From v0.2.98 every archive has the
notices, and v0.2.97 has them as a file beside the archives.

1. **Attach `THIRD-PARTY-NOTICES.txt` to the older releases.** No archive changes. It is one upload for each release. What a
   release contains changed over time (OpenSSL, markdown-yo and the Lean slice came at some point), so the file would name
   pieces that an old release does not have; its first lines have to say so.
2. **Repack the old archives.** Their hashes change, which breaks who pinned them.
3. **Remove the old releases.** That breaks pinned projects and the bootstrap from an older seed.
4. **Leave them.**

## Recommendation

Option 1, for every release that has archives, with one sentence on top: "This file lists the work by others in the downloads
of Yo up to v0.2.97; an older release may contain only some of it." It repairs what can be repaired without breaking anyone. A
script can do it, after the maintainer's yes, because it changes published releases.

## Verdict

Maintainer, 2026-12-30: do what is recommended. Option 1. When v0.2.98 is published, its `THIRD-PARTY-NOTICES.txt`, with the sentence above and the GPL-2.0 text for
mimalloc's generated pages, is added to every release that has archives or portable C, and replaces v0.2.97's file. No
archive is touched; the notes get one line that names the file.
