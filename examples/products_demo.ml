let[@zero_alloc] rec summarize count total = function
  | [] -> #(~count, ~total)
  | value :: rest -> summarize (count + 1) (total + value) rest

let run () =
  let odd_squares = [ n * n for n = 1 to 5 when n mod 2 <> 0 ] in
  let #(~count, ~total) = summarize 0 0 odd_squares in
  Printf.printf "odd squares: count=%d total=%d\n" count total
