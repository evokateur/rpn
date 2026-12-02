#!/bin/zsh
# Install rpn by symlinking it into a directory. Run: ./install.zsh [dir]
# The directory defaults to ~/bin.

emulate -L zsh
setopt err_exit

src=${0:A:h}
dest=${1:-~/bin}/rpn

ln -s "$src/rpn" "$dest"
print "Created symbolic link at ${(D)dest:a}"

if [[ -f $src/test.zsh ]]; then
  print "Testing.."
  "$src/test.zsh"
fi
