{
  open Calc_parser
  exception Error of string
}

rule token = parse
  | [' ' '\t' '\r' '\n']+ { token lexbuf }
  | ['0'-'9']+ as digits {
      match int_of_string_opt digits with
      | Some n -> INTEGER n
      | None -> raise (Error "integer out of range")
    }
  | '+' { PLUS }
  | '*' { TIMES }
  | '(' { LPAREN }
  | ')' { RPAREN }
  | eof { EOF }
  | _ as character { raise (Error (Printf.sprintf "unexpected character %C" character)) }
