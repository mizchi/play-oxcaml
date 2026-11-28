type _ t =
  | Int : int -> int t
  | Add : int t * int t -> int t
  | Mul : int t * int t -> int t
  | Less : int t * int t -> bool t
  | If : bool t * 'a t * 'a t -> 'a t

let rec eval : type a. a t -> a = function
  | Int n -> n
  | Add (lhs, rhs) -> eval lhs + eval rhs
  | Mul (lhs, rhs) -> eval lhs * eval rhs
  | Less (lhs, rhs) -> eval lhs < eval rhs
  | If (condition, yes, no) -> if eval condition then eval yes else eval no

let run () =
  let condition = Less (Int 2, Int 3) in
  let result = If (condition, Mul (Int 6, Int 7), Int 0) in
  Printf.printf "condition=%b result=%d\n" (eval condition) (eval result)
