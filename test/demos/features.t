The examples show the result of each feature.

  $ ../../examples/main.exe
  [gadt]
  condition=true result=42
  [modules]
  exact: OxCaml=1, ocaml=1, oxcaml=1
  folded: ocaml=1, oxcaml=2
  [effects]
  rate=0 total=100 events=priced
  rate=8 total=108 events=priced
  [products]
  odd squares: count=3 total=35
  [nullable]
  first=found
  empty=missing
  [locality]
  width=6
  [calc]
  2+3*4 = 14
  (2+3)*4 = 20

The lexer and parser reject different kinds of invalid input.

  $ ../../examples/main.exe calc '2 + @'
  2 + @: unexpected character '@'
  [2]
  $ ../../examples/main.exe calc '2 + )'
  2 + ): expected an arithmetic expression
  [2]

The GADT prevents a Boolean expression from becoming an operand of addition.

  $ cp ../../examples/typed_expr.ml .
  $ ocamlc -c typed_expr.ml
  $ cat > wrong_type.ml <<'EOF'
  > open Typed_expr
  > let _ = Add (Less (Int 1, Int 2), Int 3)
  > EOF
  $ ocamlc -color never -error-style short -i wrong_type.ml > diagnostic.txt 2>&1
  [2]
  $ grep -Eq 'bool (Typed_expr\.)?t' diagnostic.txt
  $ grep -Eq 'int (Typed_expr\.)?t' diagnostic.txt

The type checker rejects invoking a callback twice through a once binding.

  $ cat > twice.ml <<'EOF'
  > let twice (callback @ once) =
  >   callback ();
  >   callback ()
  > EOF
  $ ocamlc -color never -error-style short -i twice.ml > diagnostic.txt 2>&1
  [2]
  $ grep -Fq 'defined as once and has already been used' diagnostic.txt
