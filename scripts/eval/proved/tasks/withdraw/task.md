Write `withdraw`. When the account holds at least `amount`, the function takes it from `balance` and returns the new balance.
Otherwise it leaves `balance` as it is, adds 1 to `refused`, and returns `.Err(.TooMuch(missing : m))`, where `m` is how much more the
account would need. `refused` stays at `u32.MAX` once it is there.
