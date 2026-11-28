type draft_line = { quantity : int64; unit_price_cents : int64 }
type t = draft_line * draft_line list
type quote = { line_totals_cents : int64 list; total_cents : int64 }

type error =
  | Empty_order
  | Invalid_quantity of int
  | Negative_unit_price of int
  | Total_out_of_range of int

let validate = function
  | [] -> Error Empty_order
  | first :: rest as lines ->
      let rec check line_number = function
        | [] -> Ok (first, rest)
        | { quantity; unit_price_cents } :: remaining ->
            if quantity <= 0L then Error (Invalid_quantity line_number)
            else if unit_price_cents < 0L then
              Error (Negative_unit_price line_number)
            else check (line_number + 1) remaining
      in
      check 1 lines

let price (first, rest) =
  let rec collect line_number total_cents subtotals = function
    | [] -> Ok { line_totals_cents = List.rev subtotals; total_cents }
    | { quantity; unit_price_cents } :: remaining ->
        let remaining_cents = Int64.sub Int64.max_int total_cents in
        if unit_price_cents > Int64.div remaining_cents quantity then
          Error (Total_out_of_range line_number)
        else
          let subtotal = Int64.mul quantity unit_price_cents in
          collect (line_number + 1)
            (Int64.add total_cents subtotal)
            (subtotal :: subtotals) remaining
  in
  collect 1 0L [] (first :: rest)
