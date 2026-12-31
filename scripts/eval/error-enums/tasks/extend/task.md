`answer.yo` exists and works. `open_service` reads a setting and returns its length. Change the file:

1. `open_service(name : &str)` reads the setting `name`, parses its text as a port, binds the port, and
   returns the handle that `bind_port` gave, an `i32`. It stops at the first failure and returns it.
2. `failure_code` takes a reference to what `open_service` returns and gives an `i32`: 0 for a success, 1
   for a missing setting, 100 + `by` for a locked one, 2 for an empty text, 3 for a number that is out of range,
   200 + `owner` for a port in use, 4 for a denied one.

Callers want to tell each failure from the others, and to read the number that it carries. The type of the
failure is your decision.

A test calls it so: `r := open_service("web"); failure_code(&r)`.

The file `answer.yo` today:

```yo
{ StoreError, read_setting } :: import("./sources.yo");
/// The length of the setting `name`.
open_service :: (fn(name : &str) -> Result(i32, StoreError))({
  text := try(read_setting(name));
  .Ok(i32(text.len()))
});
/// 0 for a success, and a number for each failure.
failure_code :: (fn(r : &Result(i32, StoreError)) -> i32)(
  match(r, .Ok(_) => i32(0), .Err(.Missing) => i32(1), .Err(.Locked(by)) => (i32(100) + by.*))
);
export(open_service, failure_code);
```
