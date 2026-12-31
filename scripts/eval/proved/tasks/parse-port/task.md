Write `parse_port`. `text` holds the ASCII bytes of a port number in decimal, for example `[56, 48]` for `80`. The function returns the
port, a number from 1 to 65535. For an empty text it returns `.Err(.Empty)`. It reads from the left and stops at the first problem: a byte that
is no digit is `.Err(.BadByte(at : i))` with its index, and a number that has become greater than 65535 is `.Err(.OutOfRange)`. A text that is
read to its end and says 0 is `.Err(.OutOfRange)` too. Zeros at the front are allowed, and the text may be of any length.
