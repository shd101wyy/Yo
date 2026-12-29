Write `answer.yo`. It exports two functions.

1. `show_profile(id : i32)` loads the user with `load_user`, renders the profile with `render_profile`, sends it with
   `send_text`, and returns the number of bytes sent, an `i32`. It stops at the first failure and returns it.
2. `failure_code` takes a reference to what `show_profile` returns and gives an `i32`: 0 for a success, 1 when the
   store is offline, 100 + `block` for a corrupt store, 2000 + `id` for a user that is not found, 300 + `days` for a
   suspended one, 400 + `len` for a profile that is too long, 5 when sending is refused, and 600 + `waiting` when the
   queue is full.

Callers want to tell each failure from the others, and to read the number that it carries. The type of the
failure is your decision.

A test calls it so: `r := show_profile(i32(1)); failure_code(&r)`.
