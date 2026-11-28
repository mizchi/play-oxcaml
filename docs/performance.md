# OxCaml のパフォーマンスチューニング

実データで時間がかかる処理を絞り込み、同じ入力で変更前後を測ります。目標がスループットなら毎秒の処理件数、レイテンシなら p50 や p99、GC 負荷なら処理1回あたりのヒープ割り当て量を記録します。

## ネイティブビルドで基準を取る

```sh
opam exec --switch=. -- dune build --profile release ./bin/main.exe
./_build/default/bin/main.exe
```

このリポジトリの `release` プロファイルは `-g` を渡します。macOS では Instruments の Time Profiler で実行ファイルをサンプリングし、CPU 時間が集中する関数を探します。Linux では `perf` が使えます。比較する際は入力、並列度、コンパイラとビルドフラグを揃えます。 [OCaml のプロファイリングガイド](https://ocaml.org/docs/profiling)

割り当て量は `Gc.allocated_bytes ()` の前後差分を取り、処理回数で割ります。GC がレイテンシのばらつきに関係していそうなら、`Runtime_events` でコレクションの時間や minor heap からの昇格を追えます。 [Gc API](https://ocaml.org/manual/5.4/api/Gc.html) · [Runtime events](https://ocaml.org/manual/5.4/runtime-tracing.html)

## 測定結果に合わせて変更する

| 観測したこと | 試す変更 |
| --- | --- |
| ループ内で短命なタプルやレコードを多数作る | その場で使い切る値に `stack_` を付け、受け取る関数の引数を `@ local` にします。モジュールをまたぐ引数のモードは `.mli` に記述します。 [スタック割り当て](https://oxcaml.org/documentation/stack-allocation/intro/) |
| 数値を関数間で受け渡すたびにボックス化する | 数値計算の内側で `float#` や `int64#` を使い、既存 API に渡す境界で必要な表現に変換します。 [非ボックス型](https://oxcaml.org/documentation/unboxed-types/intro/) |
| 同じ処理が CPU 時間の大半を占める | アルゴリズムやデータ構造を見直します。Flambda 2 の `-O2` と `-O3` を試す場合は、同じ入力で実行時間とバイナリサイズを比較します。このプロジェクトで `-O3` を使う場合はコンパイラフラグとして明示します。 |

## `[@zero_alloc]` で回帰を検出する

ヒープ割り当てを抑えたい関数は、`[@zero_alloc]` を付けるとネイティブコンパイルで検査できます。[`lib/sum.ml`](../lib/sum.ml) の `sum_with_offset` に付けても、OxCaml `5.4.0-ox9` でビルドでき、実行結果は `42` でした。

```ocaml
let[@zero_alloc] sum_with_offset left offset =
  let pair = stack_ (left, offset) in
  sum_pair pair [@nontail]
```

`[@zero_alloc]` はスタックへの割り当てを許します。通常の検査はバックトレース付きの例外で抜ける経路を除外します。そこも含める場合は `[@zero_alloc strict]` を使います。最適化で初めて割り当てが除去される関数には `[@zero_alloc opt]` を付け、対象のビルドで `-zero-alloc-check all` を渡します。 [Zero_alloc checker](https://oxcaml.org/documentation/miscellaneous-extensions/zero_alloc_check/)

## 割り当て量を再現する

リポジトリのルートで次のコマンドを実行します。ペアを作って加算する2つの関数をそれぞれ10万回呼び出します。

Flambda 2 がペアを消し込むと割り当て方式の違いを測れないため、この実験では `[@inline never]` で関数境界を保ちます。

```sh
opam exec --switch=. -- sh <<'SH'
set -eu
bench_dir=$(mktemp -d)
trap 'rm -rf -- "$bench_dir"' EXIT
cd "$bench_dir"

cat > allocation.ml <<'OCAML'
let[@inline never] make_heap_pair left right = left, right

let[@inline never] sum_pair (pair @ local) =
  let left, right = pair in
  left + right

let[@inline never] heap_sum n = sum_pair (make_heap_pair n 22)

let[@inline never][@zero_alloc] stack_sum n =
  let pair = stack_ (n, 22) in
  sum_pair pair [@nontail]

let measure label sum =
  let checksum = ref 0 in
  let before = Gc.allocated_bytes () in
  for n = 1 to 100_000 do
    checksum := !checksum + sum n
  done;
  let bytes = Gc.allocated_bytes () -. before in
  Printf.printf "%s: %.0f bytes, checksum=%d\n" label bytes !checksum

let () =
  measure "heap" heap_sum;
  measure "stack" stack_sum
OCAML

ocamlopt -O3 -zero-alloc-check all -o allocation.exe allocation.ml
./allocation.exe
SH
```

Apple Silicon の Mac と OxCaml `5.4.0-ox9` での出力です。

```text
heap: 2400080 bytes, checksum=5002250000
stack: 80 bytes, checksum=5002250000
```

計算結果は一致し、ヒープに割り当てた量は1回あたり24バイト減りました。数値は10万回分の累積ヒープ割り当て量です。実行時間の効果は、実際に使う入力とビルド条件で測ります。

## Domain で並列に二乗和を計算する

`examples/parallel/` のサンプルは、不変配列の区間ごとに整数の二乗和を求め、呼び出し元で足し合わせます。`--domains` は呼び出し元も含む上限です。既定は最大2 Domain で、要素数と `Domain.recommended_domain_count ()` を超えない範囲で分割します。 [アルゴリズムの実装](../examples/parallel/square_sum.ml)

```sh
just parallel --size 1000000 --domains 4
just bench-parallel
```

`Domain.Safe.spawn` はワーカーに `portable` な関数を要求します。各ワーカーは同じ `int iarray` を読み、自分の区間の部分和だけを返します。通常の `ref` を呼び出し元とワーカーの両方で書き換えると、コンパイラが拒否することもテストしています。 [OxCaml の並列処理ガイド](https://oxcaml.org/documentation/tutorials/intro-to-parallelism-part-1/) · [コンパイル診断のテスト](../test/parallel/portable.t)

ループ内では累積値を `int64#` で持ち、`[@zero_alloc]` でヒープ割り当てを検査します。Domain の戻り値として渡す区間の部分和は、ループを抜けてから `int64` に変換します。演算は `Int64` と同じ剰余 `2^64` で行います。 [非ボックス型](https://oxcaml.org/documentation/unboxed-types/intro/)

独立した実行ファイルのため、処理1回ごとに必要なワーカーを起動して `join` します。サーバーから繰り返し呼ぶ処理では、ワーカーの起動コストを避けるために既存のプールへ処理を渡す構成が向きます。 [OxCaml のスケジューラー](https://github.com/janestreet/parallel#parallelism)

### 実測

Apple M5（10コア）、macOS `26.6.2`、OxCaml `5.4.0-ox9` で、200万要素を20周しました。Dune の `release` でビルドし、hyperfine `2.0.0` でウォームアップ2回の後に各12回を測定しました。時間にはプロセス起動、配列生成、Domain の生成と終了を含みます。

| カーネル | Domain 数 | 実時間の平均 ± 標準偏差 | CPU 時間の平均 ± 標準偏差 |
| --- | ---: | ---: | ---: |
| Boxed | 1 | 62.8 ± 1.6 ms | 61.2 ± 1.6 ms |
| Unboxed | 1 | 41.1 ± 1.4 ms | 40.0 ± 1.4 ms |
| Unboxed | 2 | 30.2 ± 2.4 ms | 46.3 ± 2.1 ms |
| Unboxed | 4 | 26.1 ± 2.2 ms | 55.6 ± 3.9 ms |

すべてのケースでチェックサムは `218460163840` でした。1 Domain で配列生成後に測った累積ヒープ割り当て量は、Boxed が `960001544` バイト、Unboxed が `2024` バイトでした。両カーネルの1要素分の関数は `[@inline never]` で揃え、関数境界を越える累積値の表現の違いを測っています。

この入力では、Unboxed を1 Domain から4 Domain にすると実時間は約37%短くなり、合計CPU時間は約39%増えました。`just bench-parallel` は個々の測定値を `_build/parallel/benchmark.json` に出力します。
