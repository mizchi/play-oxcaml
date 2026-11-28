The CLI prints the sum.

  $ ../bin/main.exe
  42

Returning a stack-allocated pair from the region that owns it is rejected.

  $ cat > escape.ml <<'EOF'
  > let escape left right =
  >   let pair = stack_ (left, right) in
  >   pair
  > EOF
  $ ocamlc -color never -error-style short -i escape.ml > diagnostic.txt 2>&1
  [2]
  $ grep -F 'stack_-allocated' diagnostic.txt
  Error: This value is local because it is stack_-allocated.
  $ grep -F 'function return value' diagnostic.txt
           because it is a function return value.
