# Work by others in Yo, and its licences

**Status:** landed (v0.2.98). Audited 2026-12-30 against the downloads of v0.2.96 and the tree of v0.2.98. These are our
readings of licence texts, not legal advice.

- `THIRD-PARTY-NOTICES.txt` holds every text that a licence asks us to pass on. Every release archive carries it, and
  the portable C has it as a comment on top (`scripts/assemble-bundle.sh`, `scripts/pack-portable-c.sh`).
- `scripts/check-notices.sh` checks that it is complete and names the versions in use (CI `tree-hygiene`), and that an
  archive has it (the release, before it packs).
- **A change that brings in work by others**, or moves one of these versions, reads the licence first, then adds the
  section, a line in the check, and a row here.

"Met" means that we found the duty and how it is kept. "Missing" and "unclear" name the issue.

## In the downloads of Yo

| Piece | Where | Origin | Licence | It asks for | How we meet it | State |
| --- | --- | --- | --- | --- | --- | --- |
| musl 1.2.5 | `bin/yo` of the Linux archives, static | Alpine 3.20 | MIT, parts BSD | the notice in all copies | notices §1 | met from v0.2.98; the releases from v0.2.0 to v0.2.98 have the notices as an added file ([record](../../issues/fixed/2026-12-30-do-the-published-releases-get-the-notices-too.md)) |
| OpenSSL 3.3 | `bin/yo` of the Linux archives, static (`scripts/musl-compile.sh`) | Alpine 3.20 | Apache-2.0 | a copy of the licence; it has no NOTICE file | notices §2, §8 | met |
| OpenSSL on macOS | not in the download: linked weakly, taken from the user's machine | Homebrew | Apache-2.0 | nothing of us | - | met |
| mimalloc 3.5.1 | `bin/yo` of the Linux archives; `vendor/mimalloc` in every archive | git submodule | MIT | the notice in all copies | notices §3, `vendor/mimalloc/LICENSE` | met |
| mimalloc's `docs/`, `bin/` | in the archives up to v0.2.97 | the submodule | Doxygen's scripts: MIT and GPL-2.0; its own programs: MIT | GPL-2.0: its text | not shipped since v0.2.98; the build reads `include/` and `src/` | met |
| libgcc, start files | `bin/yo` of the Linux archives | GCC 13, Alpine | GPL-3.0 with the GCC Runtime Library Exception 3.1 | nothing for a program compiled with GCC or Clang | the exception | met |
| C runtime of MSVC | `bin/yo.exe`, static | Visual Studio on GitHub's runner | Microsoft's terms: its libraries may go into programs | no notice | - | met |
| Unicode data 15.1, 17.0 | `std/string/unicode.yo`; tables of markdown-yo in `bin/yo` | Unicode Character Database | Unicode License v3 | the notice with the data or its documentation | notices §4 | met |
| HTML character names | `std/encoding/html-entities.yo`; a table of markdown-yo in `bin/yo` | WHATWG `entities.json` | BSD-3-Clause in source code, else CC BY 4.0 | the notice in source and binary | notices §5 | met |
| Slice of Lean 4 | `std/spec/lean-slice.ndjson` | Lean 4.38.0-rc1 | Apache-2.0 | the licence, notices, a statement of changes | `lean-slice-license.md`, `lean-slice-notice.md`, notices §6; `scripts/lean-slice/check-bundle.sh` | met |
| Rules of the proof kernel | `src/kernel/`, so `bin/yo` | follows Lean's `type_checker.cpp` and `inductive.cpp`; the code is Yo | Apache-2.0, if it counts as derived | the same | notices §6 names both files and their copyright | met |
| markdown-yo 0.0.40 | `bin/yo` (`src/doc/render-html.yo`) | the same author | MIT | the notice | notices §7 | met |
| linkify-it, markdown-it and its plugins, mdurl, mime-db, uc.micro, crossnote, case-anything, mimoza, html-escaper, vscode-markdown-extended | in markdown-yo: ports and generated tables | npm | MIT; crossnote NCSA | the notice in all copies | notices §7 | met |
| markdown-it-html5-embed 1.0.0 | in markdown-yo: `src/inline/html5-embed.yo` is written after it | npm | MPL-2.0 | the source of the file under the MPL, and where to get it | that file is MPL-2.0, with the header; notices §7 says where it is, §9 has the text | met, [verdict](../../issues/questions/2026-12-30-is-the-html5-embed-of-markdown-yo-under-the-mpl.md): the header comes with markdown-yo's next release |
| Portable C (`.c.gz`) | the C of `bin/yo` | - | Yo's, and §4 to §7 of the notices | as above | the comment on top | met from v0.2.98 |
| VS Code extension | `yolang-*.vsix` | our grammar and client; vscode-languageclient and 7 more npm packages | MIT, ISC | the notice | each package has its licence file in the `.vsix` | met |

## In the repository only

| Piece | Where | Origin | Licence | State |
| --- | --- | --- | --- | --- |
| Security patches of musl | `scripts/toolchain/musl/` | musl's git | MIT | met: `origins` there names the commit and the author of each, the text is in notices §1 |
| Exports for the kernel's tests | `tests/cli-cases/kernel-check-*` | written for the tests; some state declarations of Lean's core | Apache-2.0 for those | met: notices §6 |
| Rust twins of the borrow tests | `tests/origins/rust/` | written for the tests | ours | met |
| Coding guidelines | `AGENTS.md`, last section | andrej-karpathy-skills | "MIT" in its README, with no licence file | unclear: credited by link, [issue](../../issues/2026-12-30-the-guidelines-in-agents-md-do-not-name-their-licence.md) |
| Logos | `docs/assets/`, `Yo_logo.png` | the project's own | ours | met |

Written from a specification or a paper, with no code taken, so no duty: SHA-1, SHA-2, MD5, HMAC, CRC-32, base64, UTF-8,
JSON, TOML and CSV (RFCs, FIPS), Punycode in markdown-yo (below), LZMA in `src/xz.yo` (a specification in the public domain), SipHash-1-3 (its reference is
CC0), PCG in `std/rand.yo` (the published algorithm), FNV-1a, TLSF in `std/heap/tlsf.yo`, Knuth's Algorithm D in
`std/big-nat.yo`, Thompson's construction in `std/regex`, Maranget's match check, and the io_uring layer in
`src/codegen/async/runtime-io-linux.yo` (from v0.2.99 on: the kernel's `<linux/io_uring.h>`, which offers MIT, and the man
pages; names, comments and code are ours, [record](../../issues/fixed/2026-12-30-does-the-io-uring-layer-owe-liburing-a-notice.md)).
The ranges in `std/regex/unicode.yo` are written by hand.

## Published beside the releases

| Piece | Where | Licence | State |
| --- | --- | --- | --- |
| Bundled C toolchain | releases `toolchain-22.1.8-1`, `-2` and `-3` | LLVM's, GPL-3.0 with the exception, LGPL-2.1, GPL-2.0 with the syscall note, MIT, BSD, Zlib; from -3 on ZPL-2.1 (mingw-w64) | `NOTICES/`, `manifest.tsv` and the sources of glibc and GCC are there. The texts of the work by others inside LLVM and GCC's C++ library are inside from `toolchain-22.1.8-2` on and beside the archives of -1, [issue](../../issues/fixed/2026-12-30-the-toolchain-archives-lack-the-licences-inside-llvm.md) |
| Exports of Lean's core | release `lean-slice` | Apache-2.0 | met: `LICENSE.txt`, `ATTRIBUTION.txt` |
| Lean Kernel Arena, a part | release `kernel-arena-2026-12-21` | Apache-2.0 | met: `LICENSE.txt`, `ATTRIBUTION.txt`; eleven tests that transcribe a paper are left out |

Nothing of Apple's SDK is in anything we build, upload or commit, and the SDK stays on the Mac (decided 2026-12-30;
[`BUNDLED_TOOLCHAIN.md`](../backlog/BUNDLED_TOOLCHAIN.md)). The search of 2026-12-30 over the tree, the lanes' notes and logs
and the worktrees on the Linux machine found no file of it.

## markdown-yo, file by file

Read on 2026-12-31 at markdown-yo v0.0.41, with one question per file of `src/`: does it follow another project's steps,
tables or names? Every project named here has its text in `THIRD-PARTY-NOTICES.txt`, §7.

| Files of `src/` | Follows |
| --- | --- |
| `block/{blockquote,code,fence,heading,hr,html-block,lheading,list,paragraph,parser,reference,state,table,terminators}.yo` | markdown-it |
| `inline/{autolink,backticks,emphasis,emphasis-post,entity,escape,html-inline,link,newline,parser,render,state,strikethrough,strikethrough-post}.yo`, `normalize.yo`, `parser.yo`, `renderer.yo`, `common/unescape.yo` | markdown-it |
| `block/{abbr,deflist,footnote}.yo`, `inline/{footnote,mark,subscript,superscript}.yo` | the markdown-it plugins of those names |
| `inline/emoji.yo`, `data/{emoji-data,emoji-shortcuts}.yo` | markdown-it-emoji |
| `inline/linkify.yo`, `linkify/{matcher,re}.yo` | markdown-it, linkify-it, crossnote |
| `data/tlds.yo` | linkify-it, uc.micro (Unicode) |
| `block/{callout,colon-fence,math}.yo`, `inline/{attributes,critic,embedding,math,wikilink}.yo`, `common/{block-info,math}.yo` | crossnote |
| `block/admonition.yo` | crossnote, vscode-markdown-extended |
| `common/block-attributes.yo` | crossnote, case-anything |
| `data/case-data.yo` | case-anything's use of Unicode data |
| `inline/html5-embed.yo` | markdown-it-html5-embed (MPL-2.0), mimoza, crossnote |
| `data/html5-embed-mime-data.yo` | mime-db, mimoza |
| `common/utils.yo` | markdown-it, html-escaper (the five entities) |
| `common/normalize-link.yo` | mdurl |
| `common/entities.yo` | the WHATWG table |
| `data/math-data.yo` | Unicode data, read from Node |
| `data/fontawesome-data.yo` | crossnote's list of Font Awesome's class names; no icon, font or code of Font Awesome |
| `common/punycode.yo` | RFC 3492: its algorithm and names, none of the structure, error checks or domain helpers of punycode.js |
| `common/base64.yo` | the WHATWG and ECMAScript definitions of `atob` and `decodeURIComponent` |
| `inline/tag.yo` | crossnote |
| `lib.yo`, `main.yo`, `types.yo`, `wasm-api.yo` | nothing: markdown-yo's own |

## What CI downloads

Tools that run in CI and are not passed on: Z3 (MIT), Wasmtime (Apache-2.0 with LLVM exceptions), Emscripten (MIT or
NCSA), Lean (Apache-2.0), LLVM, Alpine's and Debian's packages, Node and `vsce` (MIT). Their licences put no condition on
running them. Xcode and Visual Studio are used on GitHub's macOS and Windows runners, where they are installed. The arena's
nightly job reads its suite (Apache-2.0) and keeps only the verdicts.

## In a program that a user compiles

The runtime and `std` ask for nothing (the LLVM exceptions in `LICENSE.md`). mimalloc, a static musl, the Unicode data and
the WHATWG names ask for their notice: `docs/en-US/BUILD_SYSTEM.md`, "Licences of what a program contains".

## The example projects of the README

raylib-yo, tetris-yo, http-server-demo-yo, markdown-it-yo and markdown-yo say MIT in `yo.toml`. On 2026-12-30 none had a
licence file. markdown-yo and markdown-it-yo have one now, with their notices; the other three do not
([issue](../../issues/2026-12-30-three-example-projects-have-no-licence-file.md)). They vendor nothing: raylib comes from the
system or is fetched when the project is built.
