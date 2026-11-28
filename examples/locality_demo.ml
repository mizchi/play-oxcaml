let[@inline never] [@zero_alloc] bounds low high = exclave_ stack_ (low, high)

let[@inline never] [@zero_alloc] span (limits @ local) =
  let low, high = limits in
  high - low

let[@zero_alloc] width low high =
  let limits = bounds low high in
  span limits [@nontail]

let finish (callback @ once) = callback ()
let run () = finish (fun () -> Printf.printf "width=%d\n" (width 4 10))
