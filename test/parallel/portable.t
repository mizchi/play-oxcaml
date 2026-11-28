A worker cannot modify an ordinary ref captured from the caller.

  $ cat > race.ml <<'EOF'
  > let race () =
  >   let counter = ref 0 in
  >   let worker =
  >     (Domain.Safe.spawn [@alert "-do_not_spawn_domains"]) (fun () -> incr counter)
  >   in
  >   incr counter;
  >   Domain.join worker
  > EOF
  $ ocamlc -color never -error-style short -i race.ml > diagnostic.txt 2>&1
  [2]
  $ grep -F 'Error: This value is contended' diagnostic.txt
  Error: This value is contended
  $ grep -Fq 'expected to be portable.' diagnostic.txt
