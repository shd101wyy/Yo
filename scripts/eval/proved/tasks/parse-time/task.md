Write `parse_time`. `text` holds the ASCII bytes of a time of day such as `09:45`: two digits, a colon (byte 58), two digits. The function returns the minutes since midnight. A text whose length
is not 5 is `.Err(.Length)`. Otherwise it reads from the left, and the first byte that is not a digit where a digit has to be, or not a colon in the middle, is
`.Err(.BadByte(at : i))` with its index. When the form is right and the hour is above 23 or the minute above 59, it returns `.Err(.OutOfRange)`.
