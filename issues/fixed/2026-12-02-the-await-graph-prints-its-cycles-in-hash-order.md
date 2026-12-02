# `YO_DEBUG_AWAIT_GRAPH=1` prints its cycles, and the sites in each, in hash order

**Severity:** S3 — a debug report and its CLI golden only: the counts are right, but two runs of one program can print the cycle lines in a different order, so `tests/cli-cases/await-graph-line-under-the-env-var` fails at random.

## Reproducer

The CLI case's fixture (`tests/cli-cases/await-graph-line-under-the-env-var/fixture/main.yo`: `fib` awaits itself, `ping` and `pong` await each other), run a few times:

```bash
YO_DEBUG_AWAIT_GRAPH=1 yo check main.yo
```

## Observed

The golden recorded when the case was added (#2218):

```text
yo: await-graph cycle: main.yo:14:4
yo: await-graph cycle: main.yo:26:4 -> main.yo:20:4
```

A run of the tree-built compiler of develop `2b2f9a490`:

```text
yo: await-graph cycle: main.yo:20:4 -> main.yo:26:4
yo: await-graph cycle: main.yo:14:4
```

`scripts/cli-diff-test.sh await-graph-line-under-the-env-var` reports `GOLDEN-DIFF`.

## Root cause

`await_graph_cycles` (`src/evaluator/async/await-analysis.yo`) runs Tarjan's algorithm from the keys of `g_ag_nodes`, a `HashMap`, and over edge lists built from it, so the order of the components and of the instances in each follows the map's buckets, which vary between runs. `print_await_graph_if_requested` printed them in that order, and the `YO_DEBUG_AWAIT_GRAPH=2` site list likewise.

## Fix

The report sorts what it prints: the sites of each cycle, the cycle lines, and the `=2` site lines. A cycle is a strongly connected component, not a path, so its sites are listed with spaces, not ` -> `. The CLI case's golden is the sorted output.
