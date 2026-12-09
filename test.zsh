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

# Locale: a decimal-comma LC_ALL must not change the output
if locale -a 2>/dev/null | grep -qx fr_FR.UTF-8; then
  LC_ALL=fr_FR.UTF-8 ok 3.8  4 3 5 2 5 ∑ 5 /
else
  print "SKIP: fr_FR.UTF-8 locale not installed"
fi

print "$pass passed, $fail failed"
(( fail == 0 ))
