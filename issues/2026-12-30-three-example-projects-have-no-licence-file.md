# Three example projects have no licence file

**Severity:** S3 — raylib-yo, tetris-yo and http-server-demo-yo, which the README names as examples to learn from, say
`license = "MIT"` in `yo.toml` and have no licence text, so a reader who copies code from them has no notice to keep.

Found 2026-12-30. markdown-yo and markdown-it-yo were the same and have `LICENSE` and `THIRD-PARTY-NOTICES.txt` now.

- Each of the three needs a `LICENSE` with the MIT text.
- raylib-yo binds the system's raylib (Zlib licence) and holds none of its code.
- The web page of tetris-yo holds raylib 5.5, built in its workflow, and Emscripten's C library. Raylib's licence asks for no
  notice in a program; musl's, inside Emscripten, does. A file with it belongs beside the page.
