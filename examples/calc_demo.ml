let evaluate source =
  try
    let expression =
      Calc_parser.main Calc_lexer.token (Lexing.from_string source)
    in
    Ok (Typed_expr.eval expression)
  with
  | Calc_parser.Error -> Error "expected an arithmetic expression"
  | Calc_lexer.Error message -> Error message

let print source =
  match evaluate source with
  | Ok n -> Printf.printf "%s = %d\n" source n
  | Error message ->
      Printf.eprintf "%s: %s\n" source message;
      exit 2

let run () = List.iter print [ "2+3*4"; "(2+3)*4" ]
