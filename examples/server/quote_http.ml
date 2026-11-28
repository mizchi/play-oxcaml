module Order = Play_oxcaml_domain.Order
module Quote_order = Play_oxcaml_workflow.Quote_order

let reply ?(headers = []) status body =
  let headers =
    Http.Header.of_list
      (("content-type", "text/plain; charset=utf-8")
      :: ("connection", "close") :: headers)
  in
  Cohttp_eio.Server.respond_string ~headers ~status ~body ()

let read_int query key =
  match List.filter (fun (name, _) -> name = key) query with
  | [ (_, [ value ]) ] -> Int64.of_string_opt value
  | _ -> None

let quote query =
  match (read_int query "quantity", read_int query "unit_price_cents") with
  | Some quantity, Some unit_price_cents -> (
      let line : Order.draft_line = { quantity; unit_price_cents } in
      match Quote_order.run [ line ] with
      | Ok { total_cents; _ } -> reply `OK (Printf.sprintf "%Ld\n" total_cents)
      | Error _ -> reply `Bad_request "Invalid order.\n")
  | _ -> reply `Bad_request "Expected quantity and unit_price_cents.\n"

let respond request =
  let uri = Uri.of_string (Http.Request.resource request) in
  let meth = Http.Request.meth request in
  let reply ?headers status body =
    reply ?headers status (if meth = `HEAD then "" else body)
  in
  match (Uri.path uri, meth) with
  | "/quote", `GET ->
      let headers = Http.Request.headers request in
      if
        Http.Header.mem headers "transfer-encoding"
        ||
        match Http.Header.get_multi headers "content-length" with
        | [] | [ "0" ] -> false
        | _ -> true
      then reply `Bad_request "Expected a request without a body.\n"
      else quote (Uri.query uri)
  | "/quote", _ ->
      reply ~headers:[ ("allow", "GET") ] `Method_not_allowed "Use GET.\n"
  | _ -> reply `Not_found "Not found.\n"
