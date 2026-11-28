(** ネイティブ版と Wasm 版で共有する整数加算。 *)

val sum_with_offset : int -> int -> int
(** [sum_with_offset left offset] は [left + offset] を返します。 *)
