#!/bin/zsh
# Install rpn by symlinking rpn.zsh into a directory as `rpn`.
# Run: ./install.zsh [dir]    (dir defaults to ~/bin)
# Safe to rerun. A link into this repo (e.g. from before a rename) is updated;
# anything else named rpn is left alone.

emulate -L zsh
setopt err_exit

src=${0:A:h}
target=$src/rpn.zsh
dest=${1:-~/bin}/rpn

if [[ -L $dest && ${dest:A} == $target ]]; then
  print "Already installed at ${(D)dest:a}"
elif [[ -L $dest && $(readlink -- $dest) == $src/* ]]; then
  ln -sf "$target" "$dest"
  print "Updated symbolic link at ${(D)dest:a}"
elif [[ -e $dest || -L $dest ]]; then
  print -u2 "install.zsh: ${(D)dest:a} exists and is not a link into $src; leaving it alone"
  exit 1
else
  ln -s "$target" "$dest"
  print "Created symbolic link at ${(D)dest:a}"
fi

if [[ -f $src/test.zsh ]]; then
  print "Testing.."
  "$src/test.zsh" "$dest"
fi
