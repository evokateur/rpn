#!/bin/zsh
# Tests for rpn.
#   ./test.zsh           test ./rpn.zsh in this repo
#   ./test.zsh rpn       test the rpn found on PATH (e.g. the installed symlink)
#   ./test.zsh PATH      test the rpn at PATH

emulate -L zsh

# Resolve before cd, so relative paths and PATH lookups use the caller's view.
if (( $# )); then
  if [[ $1 == */* ]]; then rpn=${1:a}
  else rpn=$(whence -p -- $1) || { print -u2 "test.zsh: '$1' not found on PATH"; exit 2 }
  fi
  [[ -x $rpn ]] || { print -u2 "test.zsh: '$rpn' is not executable"; exit 2 }
fi
cd ${0:A:h}
: ${rpn:=$PWD/rpn.zsh}
print "Testing $rpn"

typeset -i pass=0 fail=0

# ok EXPECTED_STDOUT TOKEN...  — expect exit 0 and exact stdout
ok() {
  local want=$1; shift
  local got; got=$($rpn "$@" 2>&1)
  local rc=$?
  if (( rc == 0 )) && [[ $got == $want ]]; then
    (( pass++ ))
  else
    (( fail++ ))
    print -r -- "FAIL: rpn $*"
    print -r -- "  want: ${(q+)want} (exit 0)"
    print -r -- "  got:  ${(q+)got} (exit $rc)"
  fi
}

# err STDERR_PATTERN TOKEN...  — expect exit 1, no stdout, stderr matching pattern
err() {
  local pat=$1; shift
  local errfile=${TMPDIR:-/tmp}/rpn-test.$$
  local out msg rc
  out=$($rpn "$@" 2>$errfile); rc=$?
  msg=$(<$errfile); rm -f $errfile
  if [[ $rc == 1 && -z $out && $msg == $~pat ]]; then
    (( pass++ ))
  else
    (( fail++ ))
    print -r -- "FAIL: rpn $*"
    print -r -- "  want: stderr ~ ${(q+)pat} (exit 1)"
    print -r -- "  got:  stderr ${(q+)msg}, stdout ${(q+)out} (exit $rc)"
  fi
}

nl=$'\n'

# Original example: whole stack printed, showing the misplaced operator
ok "4.0${nl}3.0${nl}5.0${nl}1.4"  4 3 5 2 5 + 5 /

# Average
ok 3.8  4 3 5 2 5 + + + + 5 /
ok 3.8  4 3 5 2 5 ∑ 5 /
ok 3.8  4 3 5 2 5 µ
ok 3.8  4 3 5 2 5 μ          # Greek mu
ok 3.8  4 3 5 2 5 Σ 5 /      # Greek sigma
ok 7.0  7 µ
ok 7.0  7 ∑

# Arithmetic
ok 7.0    3 4 +
ok 1.0    3 2 -
ok -5.0   -3 2 -
ok 12.0   3 4 x
ok 12.0   3 4 '*'
ok 2.5    10 4 /
ok 2.5    10 4 ÷
ok 0.333333333333333  1 3 /
ok 1500.5  1.5e3 .5 +
ok 0.5    5e-1
ok 3.0    +3
ok 4.0    4.

# Help
ok "$($rpn --help)"  -h
[[ $($rpn --help) == *'⌥M    µ'* ]] && (( pass++ )) || { (( fail++ )); print "FAIL: --help lacks µ row" }

# Errors
err "*needs two values*"     3 +
err "*needs two values*"     x
err "*needs at least one*"   µ
err "*needs at least one*"   ∑
err "*division by zero*"     1 0 /
err "*division by zero*"     1 0 ÷
err "*unknown token 'foo'*"  3 foo
err "*unknown token*"        1e
err "*unknown token*"        .
err "*unknown token*"        '1 2'
err "*unknown token*"        'a[$(touch pwned)]'
[[ ! -e pwned ]] && (( pass++ )) || { (( fail++ )); rm -f pwned; print "FAIL: injection executed" }
err "*Usage*"                # no arguments

# Errors print the stack as it was before the failing token, and stop there
st="${nl}stack \(bottom → top\):"
err "rpn: '+' needs two values, stack has 1$st 3.0"  3 +
err "*$st \(empty\)"                                 x
err "rpn: division by zero$st 7.0 5.0 0.0"           3 4 + 5 0 /
err "rpn: division by zero$st 1.0 0.0"               1 0 / foo
err "rpn: unknown token 'foo'$st 3.0"                3 foo

# Durations: input and display
ok 1:30         1:30
ok 1:30         1:30:00
ok 8:05         08:05
ok 0:00:30      0:00:30
ok 0:00:00.5    0:00:00.5
ok 1:00:01.25   1:00:01.250
ok 0:00         0:00:00.0004          # rounded to the millisecond for display
ok "1.5${nl}1:30"  1.5 1:30            # mixed stack

# Durations: operators
ok 4:25      1:30 0:45 2:10 ∑
ok 4:25      1:30 0:45 2:10 Σ
ok 27:15     20:00 7:15 +             # no wrap at 24 hours
ok 0:45      1:30 0:45 -
ok -0:30     0:30 1:00 -
ok 2:15      0:45 3 x
ok 2:15      3 0:45 x
ok 2:15      0:45 3 '*'
ok 0:30      1:30 3 /
ok 0:30      1:30 3 ÷
ok 3.0       1:30 0:30 /
ok 0:00:30   0:01 2 /
ok 1:30      1:00 2:00 µ
ok 1:30      1:00 2:00 μ

# Durations: a number meets a duration in + - ∑ µ as hours (ADR 0003)
ok 13:43           11:43 2 +
ok 13:43           2 11:43 +
ok 1:45            1:00 .75 +
ok 1:30            2 0:30 -
ok 1:00            0 1:00 +             # zero hours: a falsy (( )) once broke this
ok -1:30           0:30 2 -
ok "5.0${nl}3:00"  5 1:00 2 +            # only the operands convert
ok 8:00            5 1:00 2 + ∑
ok 3:30            1:30 2 ∑
ok 3:30            1:30 2 Σ
ok 1:30            1:00 2 µ
ok 1:30            2 1:00 μ
ok 2:00            1:00 2 x              # x and / still take a plain factor
ok 0:30            1:00 2 /

# Durations: type errors
err "rpn: 'x' cannot multiply a duration and a duration$st 1:00 2:00"  1:00 2:00 x
err "rpn: '/' cannot divide a number and a duration$st 2.0 1:00"       2 1:00 /
err "rpn: '÷' cannot divide a number and a duration$st*"               2 1:00 ÷
err "rpn: division by zero$st 1:00 0:00"                            1:00 0:00 /
err "rpn: division by zero$st 1:00 0.0"                             1:00 0 /

# Durations: rejected input
for t in 1:60 1:5 1:005 :30 1: -0:30 +0:30 1.5:00 1:00:60 1:00:00. 1:00:00:00 1:30.5 '1:[$(touch pwned)]'; do
  err "rpn: unknown token '${(b)t}'*"  $t
done
[[ ! -e pwned ]] && (( pass++ )) || { (( fail++ )); rm -f pwned; print "FAIL: injection executed" }

# Locale: a decimal-comma LC_ALL must not change the output
if locale -a 2>/dev/null | grep -qx fr_FR.UTF-8; then
  LC_ALL=fr_FR.UTF-8 ok 3.8  4 3 5 2 5 ∑ 5 /
else
  print "SKIP: fr_FR.UTF-8 locale not installed"
fi

print "$pass passed, $fail failed"
(( fail == 0 ))
