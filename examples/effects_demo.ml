type _ Effect.t += Rate : int Effect.t | Emit : string -> unit Effect.t

let quote (handler @ local) subtotal =
  let rate = Effect.Safe.perform handler Rate in
  let total = subtotal + (subtotal * rate / 100) in
  Effect.Safe.perform handler (Emit "priced");
  total

let interpret ~(rate : int) subtotal =
  let events = ref [] in
  let effc : type a.
      a Effect.t -> ((a, int) Effect.Deep.continuation -> int) option = function
    | Rate -> Some (fun k -> Effect.Deep.continue k rate)
    | Emit event ->
        Some
          (fun k ->
            events := event :: !events;
            Effect.Deep.continue k ())
    | _ -> None
  in
  let total = Effect.Deep.Safe.try_with quote subtotal { effc } in
  (total, List.rev !events)

let run () =
  List.iter
    (fun rate ->
      let total, events = interpret ~rate 100 in
      Printf.printf "rate=%d total=%d events=%s\n" rate total
        (String.concat "," events))
    [ 0; 8 ]
