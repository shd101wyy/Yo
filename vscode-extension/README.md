# Yo

Support for the [Yo language](https://github.com/shd101wyy/Yo) in VS Code 1.82 and newer.

Syntax highlighting works by itself. With a `yo` binary on `PATH`, or named by the setting `yo.binPath`, the extension
starts the language server, `yo lsp`:

- diagnostics, with links to the other places that a message names
- hover: the type, the value known at compile time, the contracts of a function
- completion and signature help
- go to definition, type definition and implementation
- references, highlights and rename in the file
- symbols of the document and of the open files, folding
- quick fixes: the repairs that `yo fix` makes
- semantic colours
- formatting, on save by default

What each one does, the settings, and other editors:
[LSP.md](https://github.com/shd101wyy/Yo/blob/develop/docs/en-US/LSP.md).

## Tasks

**Terminal → Run Task…** offers two tasks for the workspace:

- **yo check**: type-check it.
- **yo test**: run its tests.

Errors they print go to the Problems panel.
