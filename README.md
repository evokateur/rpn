# rpn

Evaluates its arguments as a Reverse Polish Notation expression. Numbers are
treated as floats. The whole stack is printed at the end.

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

## Operators

| Type | Char | Does |
|------|------|------|
| `+`  | `+`  | add the top two values |
| `-`  | `-`  | `a b -` → a − b |
| `x`  | `x`  | multiply (`'*'` also works, quoted) |
| `/`  | `/`  | `a b /` → a ÷ b |
| ⌥/   | `÷`  | same as `/` |
| ⌥W   | `∑`  | sum the whole stack |
| ⌥M   | `µ`  | mean of the whole stack |

The ⌥ keys assume the US/ABC keyboard layout. Greek `Σ` and `μ` are also accepted.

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
