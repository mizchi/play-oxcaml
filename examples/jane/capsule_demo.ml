type counter = { mutable total : int }

let sample () =
  let counter = Capsule.Owned.create (fun () -> { total = 2 }) in
  let worker =
    (Domain.Safe.spawn [@alert "-do_not_spawn_domains"]) (fun () ->
        let cell = Capsule.Owned.unwrap counter in
        let before = cell.total in
        cell.total <- before + 3;
        (before, cell.total))
  in
  let before, after = Domain.join worker in
  Printf.printf "counter=%d,%d\n" before after

let%expect_test "move an owned capsule to a worker" =
  sample ();
  [%expect {| counter=2,5 |}]
