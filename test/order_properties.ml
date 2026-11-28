open Play_oxcaml_domain
open Play_oxcaml_workflow
open QCheck2

let line quantity unit_price_cents : Order.draft_line =
  { quantity; unit_price_cents }

let valid_line =
  Gen.map2
    (fun quantity price -> line (Int64.of_int quantity) (Int64.of_int price))
    (Gen.int_range 1 100)
    (Gen.int_range 0 1_000_000)

let print_lines =
  Print.list (fun ({ quantity; unit_price_cents } : Order.draft_line) ->
      Printf.sprintf "%Ld x %Ld" quantity unit_price_cents)

let totals_match_reference =
  Test.make ~name:"quote matches integer subtotals and their sum" ~count:300
    ~print:print_lines
    Gen.(list_size (int_range 1 10) valid_line)
    (fun lines ->
      let subtotals =
        List.map
          (fun ({ quantity; unit_price_cents } : Order.draft_line) ->
            Int64.to_int quantity * Int64.to_int unit_price_cents)
          lines
      in
      let expected : Order.quote =
        {
          line_totals_cents = List.map Int64.of_int subtotals;
          total_cents = Int64.of_int (List.fold_left ( + ) 0 subtotals);
        }
      in
      Quote_order.run lines = Ok expected)

let rejects_first_invalid_line =
  Test.make ~name:"quote reports the first invalid line" ~count:300
    ~print:Print.(pair print_lines bool)
    Gen.(pair (list_size (int_range 0 10) valid_line) bool)
    (fun (prefix, invalid_quantity) ->
      let position = List.length prefix + 1 in
      let invalid_line, expected_error =
        if invalid_quantity then (line 0L 10L, Order.Invalid_quantity position)
        else (line 1L (-1L), Order.Negative_unit_price position)
      in
      Quote_order.run (prefix @ [ invalid_line; line 0L (-1L) ])
      = Error expected_error)

let rejects_overflow =
  Test.make ~name:"quote detects overflow in a subtotal or in the running total"
    ~count:300 ~print:Print.int (Gen.int_range 1 1_000) (fun n ->
      let gap = Int64.of_int n in
      let quantity = Int64.succ gap in
      let excessive_price = Int64.succ (Int64.div Int64.max_int quantity) in
      let near_maximum = Int64.sub Int64.max_int gap in
      Quote_order.run [ line quantity excessive_price ]
      = Error (Order.Total_out_of_range 1)
      && Quote_order.run [ line 1L near_maximum; line 1L (Int64.succ gap) ]
         = Error (Order.Total_out_of_range 2))

let accepts_maximum_total =
  Test.make ~name:"quote accepts the maximum total and a free line" ~count:300
    ~print:Print.int (Gen.int_range 1 1_000) (fun n ->
      let remainder = Int64.of_int n in
      let first = Int64.sub Int64.max_int remainder in
      let expected : Order.quote =
        {
          line_totals_cents = [ first; remainder; 0L ];
          total_cents = Int64.max_int;
        }
      in
      Quote_order.run [ line 1L first; line 1L remainder; line 1L 0L ]
      = Ok expected)

let () =
  QCheck_base_runner.run_tests_main
    [
      totals_match_reference;
      rejects_first_invalid_line;
      rejects_overflow;
      accepts_maximum_total;
    ]
