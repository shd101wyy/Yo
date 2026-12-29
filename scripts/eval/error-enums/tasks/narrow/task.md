Write `answer.yo`. It exports two functions.

1. `page_or_default(id : i32)` fetches a page with `fetch_page` and returns its text, a `String`. When the page is not
   found it returns the text `no such page` as a success. Every other failure is returned.
2. `failure_code` takes a reference to what `page_or_default` returns and gives an `i32`: 0 for a success, 1 when the
   network is down, 1000 + `ms` when it is slow, and 200 + `line` when rendering failed.

"Not found" cannot come out of `page_or_default`, and the type of its result has to say so: a caller that matches on
every failure has no case for it. Callers want to tell each of the other failures from the rest, and to read the number that it
carries.

A test calls it so: `r := page_or_default(i32(1)); failure_code(&r)`.
