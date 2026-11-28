%token <int> INTEGER
%token PLUS TIMES LPAREN RPAREN EOF
%left PLUS
%left TIMES
%start <int Typed_expr.t> main

%%

main:
  | value = expr; EOF { value }

expr:
  | n = INTEGER { Typed_expr.Int n }
  | lhs = expr; PLUS; rhs = expr { Typed_expr.Add (lhs, rhs) }
  | lhs = expr; TIMES; rhs = expr { Typed_expr.Mul (lhs, rhs) }
  | LPAREN; value = expr; RPAREN { value }
