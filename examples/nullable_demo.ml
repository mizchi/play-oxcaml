let[@zero_alloc] rec first_nonempty : string list -> string or_null = function
  | [] -> Null
  | "" :: rest -> first_nonempty rest
  | value :: _ -> This value

let run () =
  let show : string or_null -> string = function
    | Null -> "missing"
    | This value -> value
  in
  Printf.printf "first=%s\n" (show (first_nonempty [ ""; "found"; "later" ]));
  Printf.printf "empty=%s\n" (show (first_nonempty [ "" ]))
