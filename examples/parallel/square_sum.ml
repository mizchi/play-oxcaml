module Int64_u = Stdlib_upstream_compatible.Int64_u

type kernel = Boxed | Unboxed

(* Keep the same call boundary in both versions so we can measure representation. *)
let[@inline never] boxed_step acc value =
  let x = Int64.of_int value in
  Int64.add acc (Int64.mul x x)

let[@inline never] [@zero_alloc] unboxed_step acc value =
  let x = Int64_u.of_int value in
  Int64_u.add acc (Int64_u.mul x x)

let rec boxed_loop values i stop acc =
  if i = stop then acc
  else boxed_loop values (i + 1) stop (boxed_step acc (Iarray.get values i))

let[@zero_alloc] rec unboxed_loop values i stop acc =
  if i = stop then acc
  else unboxed_loop values (i + 1) stop (unboxed_step acc (Iarray.get values i))

let sum_range kernel values start stop =
  match kernel with
  | Boxed -> boxed_loop values start stop 0L
  | Unboxed -> Int64_u.to_int64 (unboxed_loop values start stop #0L)

let sum ~kernel ~domains values =
  if domains < 1 then invalid_arg "Square_sum.sum: domains must be positive";
  let length = Iarray.length values in
  if length = 0 then 0L
  else
    let domains =
      min length (min domains (Domain.recommended_domain_count ()))
    in
    let width = length / domains and extra = length mod domains in
    let rec reduce chunk start =
      let chunk_size = if chunk < extra then width + 1 else width in
      let stop = start + chunk_size in
      if chunk = domains - 1 then sum_range kernel values start stop
      else
        (* This standalone sample bounds the number of domains before spawning. *)
        let worker =
          (Domain.Safe.spawn [@alert "-do_not_spawn_domains"]) (fun () ->
              sum_range kernel values start stop)
        in
        match reduce (chunk + 1) stop with
        | rest -> Int64.add (Domain.join worker) rest
        | exception exn ->
            let backtrace = Printexc.get_raw_backtrace () in
            (try ignore (Domain.join worker) with _ -> ());
            Printexc.raise_with_backtrace exn backtrace
    in
    reduce 0 0
