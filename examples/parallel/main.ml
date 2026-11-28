module Square_sum = Play_oxcaml_parallel.Square_sum

let () =
  let size = ref 1_000_000 in
  let rounds = ref 1 in
  let domains = ref (min 2 (Domain.recommended_domain_count ())) in
  let boxed = ref false in
  Arg.parse
    [
      ("--size", Arg.Set_int size, "N Number of input elements");
      ("--rounds", Arg.Set_int rounds, "N Number of passes over the input");
      ("--domains", Arg.Set_int domains, "N Domain limit, including the caller");
      ("--boxed", Arg.Set boxed, " Use the boxed Int64 reference kernel");
    ]
    (fun arg -> raise (Arg.Bad ("Unexpected argument: " ^ arg)))
    "Usage: main.exe [--size N] [--rounds N] [--domains N] [--boxed]";
  if !size < 0 || !size > Sys.max_array_length || !rounds < 1 || !domains < 1
  then (
    prerr_endline
      "Expected a valid array size, positive rounds, and positive domains.";
    exit 2);
  let kernel = if !boxed then Square_sum.Boxed else Square_sum.Unboxed in
  let values = Iarray.init !size (fun i -> (i land 255) - 128) in
  let checksum = ref 0L in
  let before = Gc.allocated_bytes () in
  for _ = 1 to !rounds do
    let total = Square_sum.sum ~kernel ~domains:!domains values in
    checksum := Int64.add !checksum total
  done;
  let allocated = Gc.allocated_bytes () -. before in
  Printf.printf "checksum=%Ld\n" !checksum;
  if !domains = 1 then Printf.printf "allocated_bytes=%.0f\n" allocated
