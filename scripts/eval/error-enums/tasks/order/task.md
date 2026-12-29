Write `answer.yo`. It exports two functions.

1. `place_order(line : &str)` takes a line `<article>,<quantity>`. It splits the line with `split_order`,
   parses the quantity with std's `quantity.parse(i32)`, looks the price up with `price_of`, charges price
   times quantity with `charge`, and returns the number of the receipt, an `i32`. A quantity below 1 is a failure
   of its own, found before the price is looked up. It stops at the first failure and returns it.
2. `failure_code` takes a reference to what `place_order` returns and gives an `i32`: 0 for a success, 1 for a line
   without a comma, 2 for a quantity that is no number, 3 for a quantity below 1, 4 for an unknown article, 5 for one that is
   sold out, 6 when the payment is offline, and 1000 + `limit` when it is declined.

Callers want to tell each failure from the others, and to read the number that it carries. The type of the
failure is your decision.

A test calls it so: `r := place_order("tea,2"); failure_code(&r)`.
