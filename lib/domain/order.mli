(** 数量と単価からなる注文。金額は整数のセント単位です。 *)

type draft_line = { quantity : int64; unit_price_cents : int64 }

type t
(** 1行以上あり、各行の数量が正で単価が非負の注文。 *)

type quote = { line_totals_cents : int64 list; total_cents : int64 }

type error =
  | Empty_order
  | Invalid_quantity of int
  | Negative_unit_price of int
  | Total_out_of_range of int  (** エラーに含まれる行番号は1から始まります。 *)

val validate : draft_line list -> (t, error) result
(** 入力順に検証し、最初のエラーを返します。 *)

val price : t -> (quote, error) result
(** 入力順に小計を返します。累計が [Int64.max_int] を超える行で失敗します。 *)
