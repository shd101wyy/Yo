# Does the io_uring layer owe liburing a notice?

**Kind:** design question — a licence that the texts alone do not settle. Filed 2026-12-30.

## The question

The C runtime of a Linux program that uses async I/O has its own io_uring layer (`src/codegen/async/runtime-io-linux.yo`,
`plans/reference/DROP_LIBURING.md`). Its functions have liburing's names behind the prefix `__yo_uring_`, and they take the steps of
liburing in the same order. `git log` calls it "vendored", and the file says that the names mirror liburing so that it "reads
against its proven reference implementation".

liburing is MIT or LGPL-2.1, at the user's choice. MIT asks for its notice in all copies of the code or of substantial
portions. If our layer is such a portion, the notice is owed by `yo` itself and **by every Linux program that a user builds with
async I/O**, which is what the LLVM exception of our licence is there to avoid.

What speaks for it: the names and the function boundaries are liburing's, and so is our own word "vendored". Compared with
liburing 2.9 after the prefixes and the integer types are made equal, 452 of the layer's 3,130 tokens stand in runs of twelve
or more that liburing has too. The longest are the helpers of one line that fill in a request (`io_uring_prep_sendmsg`, 25
tokens).

What speaks against it: no function of more than a few lines is the same. The set-up, submit and wait functions, the error
handling and the statistics differ. The structures, the constants and the order of the memory maps are the kernel's interface,
which leaves little choice, also for those helpers.

## Recommendation

Treat it as our own code, on two conditions: the maintainer, who knows how it was written, confirms that it was written from the
kernel's interface and not by editing liburing's files; and the comments then say so, in place of "vendored". If that cannot be
confirmed, write the ring layer anew from the kernel's documentation (about 400 lines), so that users' programs stay free of a
notice. Until the answer, `THIRD-PARTY-NOTICES.txt` has liburing's text, which serves both readings for Yo's own downloads, and
the manual does not ask users for it.

## Verdict

Maintainer, 2026-12-30: do what is recommended. The layer is written anew from the kernel's header and man pages in v0.2.99, by somebody who does not look at liburing.
Until then `THIRD-PARTY-NOTICES.txt` keeps liburing's section. Close this when the new layer has landed.
