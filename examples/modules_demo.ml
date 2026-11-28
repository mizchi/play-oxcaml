module type Word = sig
  val normalize : string -> string
end

module type Counter = sig
  val count : string list -> (string * int) list
end

module Make_counter (Word : Word) : Counter = struct
  module Counts = Map.Make (String)

  let count words =
    List.fold_left
      (fun counts word ->
        Counts.update (Word.normalize word)
          (fun previous -> Some (1 + Option.value previous ~default:0))
          counts)
      Counts.empty words
    |> Counts.bindings
end

module Exact = Make_counter (struct
  let normalize = Fun.id
end)

module Folded = Make_counter (struct
  let normalize = String.lowercase_ascii
end)

let count ~ignore_case words =
  let counter : (module Counter) =
    if ignore_case then (module Folded) else (module Exact)
  in
  let module Counter = (val counter) in
  Counter.count words

let run () =
  let words = [ "OxCaml"; "ocaml"; "oxcaml" ] in
  let show counts =
    List.map (fun (word, n) -> Printf.sprintf "%s=%d" word n) counts
    |> String.concat ", "
  in
  Printf.printf "exact: %s\n" (show (count ~ignore_case:false words));
  Printf.printf "folded: %s\n" (show (count ~ignore_case:true words))
