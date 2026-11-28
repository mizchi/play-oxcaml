open Play_oxcaml_domain
open Play_oxcaml_workflow

let parse_lines args =
  let rec parse line_number lines = function
    | [] -> Ok (List.rev lines)
    | [ _ ] -> Error "Expected a unit price for each quantity."
    | quantity :: unit_price_cents :: remaining -> (
        match
          (Int64.of_string_opt quantity, Int64.of_string_opt unit_price_cents)
        with
        | Some quantity, Some unit_price_cents ->
            let line : Order.draft_line = { quantity; unit_price_cents } in
            parse (line_number + 1) (line :: lines) remaining
        | _ ->
            Error
              (Printf.sprintf
                 "Line %d: quantity and unit price must be integers."
                 line_number))
  in
  parse 1 [] args

let describe_error = function
  | Order.Empty_order -> "An order must have at least one line."
  | Order.Invalid_quantity line ->
      Printf.sprintf "Line %d: quantity must be positive." line
  | Order.Negative_unit_price line ->
      Printf.sprintf "Line %d: unit price must be nonnegative." line
  | Order.Total_out_of_range line ->
      Printf.sprintf "Line %d: total exceeds the supported amount." line

let print_quote ({ line_totals_cents; total_cents } : Order.quote) =
  List.iteri
    (fun i subtotal -> Printf.printf "Line %d: %Ld cents\n" (i + 1) subtotal)
    line_totals_cents;
  Printf.printf "Total: %Ld cents\n" total_cents

let fail message =
  prerr_endline message;
  exit 2

let main () =
  match Array.to_list Sys.argv with
  | _ :: "quote" :: args -> (
      let quote =
        Result.bind (parse_lines args) (fun lines ->
            Result.map_error describe_error (Quote_order.run lines))
      in
      match quote with
      | Ok quote -> print_quote quote
      | Error message -> fail message)
  | [ _ ] -> Printf.printf "%d\n" (Sum.sum_with_offset 20 22)
  | _ -> fail "Usage: main [quote <quantity> <unit-price-cents> ...]"
