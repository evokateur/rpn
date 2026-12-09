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

Values are numbers (N) or durations (D), written h:mm or h:mm:ss[.fff].
Durations print as h:mm, or h:mm:ss when there are seconds.
Where + - ∑ µ combine a number with a duration, the number means hours:
1:00 .75 + is 1:45. x and / take a number as a plain factor.

Operators:
  Key   Char  Operation
  +     +     add the top two values           N N → N, D D → D, D N → D, N D → D
  -     -     subtract: a b -  →  a − b        N N → N, D D → D, D N → D, N D → D
  x     x     multiply (also quoted '*')       N N → N, D N → D, N D → D
  /     /     divide:   a b /  →  a ÷ b        N N → N, D N → D, D D → N
  ⌥/    ÷     divide (same as /)
  ⌥W    ∑     sum the whole stack              all N → N, any D → D
  ⌥M    µ     mean of the whole stack          all N → N, any D → D

  ⌥ keys assume the US/ABC keyboard layout.

On an error, rpn prints the message and the stack before the failing
token to stderr, and exits 1.

Examples:
  rpn 3 4 x                 12.0
  rpn 4 3 5 2 5 ∑ 5 /       3.8
  rpn 4 3 5 2 5 µ           3.8
  rpn 1:30 0:45 2:10 ∑      4:25
  rpn 1:30 0:30 /           3.0
  rpn 11:43 2 +             13:43
EOF
}

# fmt VALUE TYPE — print one stack entry: n (number) or d (duration, seconds).
fmt() {
  case $2 in
    (n)
      local s
      s=$(printf '%.15g' "$1")
      [[ $s == *[.eEna]* ]] || s+=.0   # 4 → 4.0; leave 1e+20, inf, nan alone
      print -r -- "$s"
      ;;
    (d)
      # Round to the millisecond for display only. h:mm when the seconds are
      # zero, else h:mm:ss with up to three fractional digits, zeros trimmed.
      local -i ms h m s f
      local sign= out frac
      (( ms = rint($1 * 1000) ))
      (( ms < 0 )) && { sign=-; (( ms = -ms )) }
      (( h = ms / 3600000, m = ms / 60000 % 60, s = ms / 1000 % 60, f = ms % 1000 ))
      out=$(printf '%s%d:%02d' "$sign" $h $m)
      if (( s || f )); then
        out+=$(printf ':%02d' $s)
        (( f )) && { frac=$(printf '%03d' $f); out+=.${frac%%0#} }
      fi
      print -r -- "$out"
      ;;
    (*) print -u2 -r -- "rpn: internal error: unknown type '$2'"; exit 2 ;;
  esac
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
# its type, n (number) or d (duration in seconds). Keep them the same length.
local -a stack types
local tok op a b ta tb total rt
local -i i

# Binary operators: "op:type-a:type-b" → result type. Missing keys are errors.
# In + and -, a number paired with a duration counts as hours.
local -A result=(
  +:n:n n  +:d:d d  +:d:n d  +:n:d d
  -:n:n n  -:d:d d  -:d:n d  -:n:d d
  x:n:n n  x:d:n d  x:n:d d
  /:n:n n  /:d:n d  /:d:d n
)
local -A verb=(+ add - subtract x multiply / divide)
local -A tname=(n number d duration)

for tok in "$@"; do
  case $tok in
    (+|-|x|\*|/|÷)
      (( $#stack >= 2 )) || die "'$tok' needs two values, stack has $#stack"
      op=${${tok/\*/x}/÷//}
      b=$stack[-1] a=$stack[-2] tb=$types[-1] ta=$types[-2]
      rt=${result[$op:$ta:$tb]-}
      [[ -n $rt ]] || die "'$tok' cannot $verb[$op] a $tname[$ta] and a $tname[$tb]"
      [[ $op == / ]] && (( b == 0 )) && die "division by zero"
      if [[ $op == [+-] && $ta != $tb ]]; then
        if [[ $ta == n ]]; then (( a *= 3600 )); else (( b *= 3600 )); fi
      fi
      stack[-2,-1]=() types[-2,-1]=()
      case $op in
        (+) stack+=$(( a + b )) ;;
        (-) stack+=$(( a - b )) ;;
        (x) stack+=$(( a * b )) ;;
        (/) stack+=$(( a / b )) ;;
      esac
      types+=$rt
      ;;
    (∑|Σ|µ|μ)
      (( $#stack >= 1 )) || die "'$tok' needs at least one value"
      # With any duration on the stack, numbers count as hours.
      rt=n
      (( $types[(I)d] )) && rt=d
      total=0.0
      for (( i = 1; i <= $#stack; i++ )); do
        if [[ $rt == d && $types[i] == n ]]; then (( total += stack[i] * 3600 ))
        else (( total += stack[i] ))
        fi
      done
      [[ $tok == (µ|μ) ]] && (( total /= $#stack ))
      stack=($total) types=($rt)
      ;;
    (*)
      # Validate before arithmetic: zsh's $(( )) would otherwise evaluate
      # arbitrary expressions (including command substitution) from input.
      if [[ $tok == (#b)([0-9]##):([0-5][0-9])(:([0-5][0-9](.[0-9]##|))|) ]]; then
        # Duration H:MM or H:MM:SS[.fff]; leading zeros are decimal in zsh.
        stack+=$(( ${match[1]}.0 * 3600 + ${match[2]} * 60 + ${match[4]:-0} )) types+=d
      elif [[ $tok == ([-+]|)([0-9]##(.[0-9]#|)|.[0-9]##)([eE]([-+]|)[0-9]##|) ]]; then
        stack+=$(( float($tok) )) types+=n
      else
        die "unknown token '$tok'"
      fi
      ;;
  esac
done

for (( i = 1; i <= $#stack; i++ )); do fmt $stack[i] $types[i]; done
