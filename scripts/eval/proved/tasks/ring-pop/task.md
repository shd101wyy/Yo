Write `pop`. `Ring` is a queue in a list of fixed length: `head` is the index of the oldest element, `count` says how many elements are in the queue, and they stand at `head`,
`head + 1` and so on, going on at the front of the list after its end. `pop` takes the oldest element out and returns it, or returns `.None` when the queue is empty. It
changes only `head` and `count`; an empty queue it leaves as it is.
