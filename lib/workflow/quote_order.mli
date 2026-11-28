(** 注文の検証と見積もりをつなぐパイプライン。 *)

open Play_oxcaml_domain

val run : Order.draft_line list -> (Order.quote, Order.error) result
(** 検証した注文を価格計算へ渡し、最初のエラーで処理を終了します。 *)
