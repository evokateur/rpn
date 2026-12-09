# rpn

Evaluates its arguments as a Reverse Polish Notation expression. Numbers are
treated as floats; `h:mm` values are durations. The whole stack is printed at the end.

```shell
$ rpn 3 4 x
12.0
$ rpn 4 3 5 2 5 ∑ 5 ÷      # sum, then divide
3.8
$ rpn 4 3 5 2 5 µ          # mean
3.8
$ rpn 4 3 5 2 5 + 5 /      # leftovers stay on the stack
4.0
3.0
5.0
1.4
```

## Durations

Write elapsed time as `h:mm` or `h:mm:ss` (seconds may have a fraction). Hours don't
wrap at 24.

```shell
$ rpn 1:30 0:45 2:10 ∑     # total time
4:25
$ rpn 1:30 3 /             # a third of it
0:30
$ rpn 1:30 0:30 /          # how many times it fits
3.0
$ rpn 0:01 2 /
0:00:30
```

Durations print as `h:mm`, or `h:mm:ss` when there are seconds, rounded to the
millisecond. A number is never taken to mean hours or minutes, so `1:30 2 +` is an
error.

## Operators

N is a number, D a duration.

| Type | Char | Does |
|------|------|------|
| `+`  | `+`  | add the top two values: N N → N, D D → D |
| `-`  | `-`  | `a b -` → a − b: N N → N, D D → D |
| `x`  | `x`  | multiply (`'*'` also works, quoted): N N → N, D N → D, N D → D |
| `/`  | `/`  | `a b /` → a ÷ b: N N → N, D N → D, D D → N |
| ⌥/   | `÷`  | same as `/` |
| ⌥W   | `∑`  | sum the whole stack (all numbers or all durations) |
| ⌥M   | `µ`  | mean of the whole stack (all numbers or all durations) |

The ⌥ keys assume the US/ABC keyboard layout. Greek `Σ` and `μ` are also accepted.

## Errors

On an error, rpn stops, prints nothing to stdout, and prints the message and the stack
as it was before the failing token to stderr. It exits with status 1.

```shell
$ rpn 5 1:30 2 +
rpn: '+' cannot add a duration and a number
stack (bottom → top): 5.0 1:30 2.0
```

## Test

Runs `./rpn.zsh` from the repo:

```shell
./test.zsh
```

## Install

Symlinks `rpn.zsh` as `rpn` into a directory in `$PATH` (default `~/bin`), then tests the
installed link:

```shell
./install.zsh [dir]
```

To test an existing install: `./test.zsh rpn`.

Requires zsh
