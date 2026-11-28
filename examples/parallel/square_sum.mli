(** 不変配列を区間に分けて整数の二乗和を計算します。 *)

type kernel = Boxed | Unboxed

val sum : kernel:kernel -> domains:int -> int iarray -> int64
(** [domains] は呼び出し元を含む Domain 数の上限です。実際の数は要素数と
    [Domain.recommended_domain_count ()] 以下に抑えます。

    積と和は [Int64] と同じ剰余 2^64 の演算です。

    [domains] が1未満の場合は [Invalid_argument] を送出します。 *)
