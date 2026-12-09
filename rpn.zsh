#!/bin/zsh
# rpn — evaluate arguments as a Reverse Polish Notation expression.

emulate -L zsh
setopt extended_glob no_unset
zmodload zsh/mathfunc
# Force '.' as the decimal point. LC_ALL overrides LC_NUMERIC, so unset it
# first, keeping its character set so ∑ and µ stay single characters.
[[ -n ${LC_ALL-} ]] && export LC_CTYPE=$LC_ALL
unset LC_ALL
export LC_NUMERIC=C

usage() {
  cat <<'EOF'
Usage: rpn TOKEN...

Evaluates its arguments as a Reverse Polish Notation expression.
Numbers are pushed onto a stack; operators pop their operands and push
the result. When done, the whole stack is printed, bottom to top.

Operators:
  Key   Char  Operation
  +     +     add the top two values
  -     -     subtract: a b -  →  a − b
  x     x     multiply (also *, which must be quoted: '*')
  /     /     divide:   a b /  →  a ÷ b
  ⌥/    ÷     divide (same as /)
  ⌥W    ∑     sum the whole stack into one value
  ⌥M    µ     mean of the whole stack

  ⌥ keys assume the US/ABC keyboard layout.

Examples:
  rpn 3 4 x                 12.0
  rpn 4 3 5 2 5 ∑ 5 /       3.8
  rpn 4 3 5 2 5 µ           3.8
EOF
}

# fmt VALUE TYPE — print one stack entry. Only type n (number) exists so far.
fmt() {
  local s
  [[ $2 == n ]] || { print -u2 -r -- "rpn: internal error: unknown type '$2'"; exit 2 }
  s=$(printf '%.15g' "$1")
  [[ $s == *[.eEna]* ]] || s+=.0   # 4 → 4.0; leave 1e+20, inf, nan alone
  print -r -- "$s"
}

# Report an error and the stack as it stood before the failing token.
# Callers must check before changing the stack, so the dump is accurate.
die() {
  local -a shown
  local v
  local -i i
  for (( i = 1; i <= $#stack; i++ )); do shown+=$(fmt $stack[i] $types[i]); done
  print -u2 -r -- "rpn: $*"
  print -u2 -r -- "stack (bottom → top): ${${shown[*]}:-(empty)}"
  exit 1
}

(( $# )) || { usage >&2; exit 1 }
[[ $1 == (-h|--help) ]] && { usage; exit 0 }

# The stack is two parallel arrays: stack[i] is a float value and types[i]
# its type, n (number). Keep them the same length.
local -a stack types
local tok a b total
local -i i

for tok in "$@"; do
  case $tok in
    (+|-|x|\*|/|÷)
      (( $#stack >= 2 )) || die "'$tok' needs two values, stack has $#stack"
      b=$stack[-1] a=$stack[-2]
      [[ $tok == (/|÷) ]] && (( b == 0 )) && die "division by zero"
      stack[-2,-1]=() types[-2,-1]=()
      case $tok in
        (+) stack+=$(( a + b )) ;;
        (-) stack+=$(( a - b )) ;;
        (x|\*) stack+=$(( a * b )) ;;
        (/|÷) stack+=$(( a / b )) ;;
      esac
      types+=n
      ;;
    (∑|Σ|µ|μ)
      (( $#stack >= 1 )) || die "'$tok' needs at least one value"
      total=0.0
      for a in $stack; do (( total += a )); done
      [[ $tok == (µ|μ) ]] && (( total /= $#stack ))
      stack=($total) types=(n)
      ;;
    (*)
      # Validate before arithmetic: zsh's $(( )) would otherwise evaluate
      # arbitrary expressions (including command substitution) from input.
      [[ $tok == (#b)([-+]|)([0-9]##(.[0-9]#|)|.[0-9]##)([eE]([-+]|)[0-9]##|) ]] ||
        die "unknown token '$tok'"
      stack+=$(( float($tok) )) types+=n
      ;;
  esac
done

for (( i = 1; i <= $#stack; i++ )); do fmt $stack[i] $types[i]; done
