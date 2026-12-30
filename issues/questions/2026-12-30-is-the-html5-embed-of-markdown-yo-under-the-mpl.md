# Is markdown-yo's HTML5 embed under the MPL 2.0?

**Kind:** design question — a licence that the texts alone do not settle. Filed 2026-12-30.

## The question

`src/inline/html5-embed.yo` of markdown-yo says that it does what markdown-it-html5-embed 1.0.0 does, rule by rule, and it
prints the plugin's messages. Version 1.0.0 of the plugin is under the Mozilla Public License 2.0; its versions up to 0.5.0 are
MIT, by the metadata on npm. The file is written in Yo, in 499 lines, and is compiled into `yo`.

If it is a "Modification" in the sense of the MPL, that one file is under the MPL: it has to say so, and who gets a program with
it has to be told where its source is. The rest of markdown-yo and of Yo is not touched, because the MPL covers files. If it
is a new work with the same behaviour, nothing is asked for. A translation into another language is usually counted as
derived; a new implementation from described behaviour is not. We cannot tell from the text which one this was.

What we do now serves both readings: `THIRD-PARTY-NOTICES.txt` names the plugin, says where the source of the file is, and has
the text of the MPL. The file itself is still marked as MIT, by markdown-yo's `LICENSE`.

## Recommendation

Mark that one file in markdown-yo as MPL-2.0, with a header that names the plugin and its author. It costs one comment and
takes nothing from users. The other way is to rewrite the rule after the plugin's MIT version 0.5.0, if that has what
crossnote needs.

## Verdict

Maintainer, 2026-12-30: do what is recommended. That file is marked MPL-2.0 in markdown-yo, with a header that names the plugin and its author. Close this when a release of
markdown-yo has the header.
