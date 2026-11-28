# OCaml / OxCaml の CLI 設計

## コマンドの形と入出力を決める

最初に、呼び出し例と期待する出力・終了コードを書きます。現行の `just run quote 2 125 3 200` は2行の注文を見積もり、小計と合計 `850 cents` を表示します。

CLI に `quote 0 125` を渡すと、数量のエラーが `stderr` に出て、終了コードは `2` になります。 [見積もりのスナップショット](../test/snapshot/order_quote.t)

| 決めること | パターン |
| --- | --- |
| コマンド | 操作が1つなら単一コマンドで始めます。操作が増えたら `quote` や `validate` のようにサブコマンドを切り、操作ごとの引数とヘルプを持たせます。 |
| 入力 | 対象を位置引数、設定を `--format` などの名前付きオプションにします。ファイル・標準入力の両方を受ける場合は、どちらを読むかを指定できるようにします。 |
| 設定 | 設定元が複数ある場合は `引数 > 環境変数 > 設定ファイル > 既定値` のように優先順を決め、重なった場合をテストします。 |
| 出力 | 結果を `stdout`、診断と進捗を `stderr` に書きます。スクリプトから使う場合は `--format json` などで機械向け出力を選べるようにし、フィールド名・型・改行をスナップショットに記録します。 |
| 終了コード | 成功に `0`、失敗には非ゼロを返します。使い方の誤りと実行時の失敗を呼び出し元が区別する場合は、コードの意味を `--help` とテストに残します。 |

## `argv` からドメインまで

`argv` → 引数の変換 → ドメインの検証 → 処理 → 出力と終了コード、の順でつなぎます。`quote` では `lib/cli.ml` が文字列を `int64` の `draft_line` に変換します。 [CLI](../lib/cli.ml)

`Order.validate` が数量や単価を検証し、成功したときだけ `Order.t` を返します。`Quote_order.run` は `Result.bind` で、この検証済みの値を `Order.price` に渡します。 [ドメインの型](../lib/domain/order.mli) · [ワークフロー](../lib/workflow/quote_order.ml)

業務上の失敗は型に持たせます。`Order.Invalid_quantity 2` をどの言語で表示し、どの終了コードにするかは CLI が決めます。ファイルや環境変数が必要になったら入口で読み、ワークフローに値として渡すと、同じ入力で PBT を実行できます。

ネイティブと Node.js 上の Wasm は `Cli.main` を共有します。見積もりの金額を `int64` のセント単位で扱うことで両方の範囲を揃え、小計や合計のオーバーフローはドメインエラーにします。 [Wasm ビルド](wasm.md)

ファイルアクセスなど実行環境に依存する機能を増やすときは、各ターゲットで正常系と失敗時の挙動を確認します。

## 引数解析の選び方

| 選択肢 | 向くケース |
| --- | --- |
| `Sys.argv` とパターンマッチ | 現在の `quote` のように、構文が固定で引数が少ない実験用 CLI。 [現在の実装](../lib/cli.ml) |
| 標準ライブラリの `Arg` | 単一コマンドに数個のオプションを追加し、標準ライブラリだけでヘルプと引数解析を持ちたいとき。 [OCaml の `Arg`](https://ocaml.org/manual/5.4/api/Arg.html) |
| Cmdliner | サブコマンド、型付きオプション、`--help` や `--version` の管理が必要な CLI。`Cmd.group` でコマンドを束ね、各コマンドの `Term` で引数を関数に渡します。 [Cmdliner チュートリアル](https://erratique.ch/software/cmdliner/doc/tutorial.html) |

Cmdliner の入口からも `Quote_order.run` を呼べます。1行だけを受ける `order-tool quote --quantity 2 --unit-price-cents 125` の実行ファイルには、Dune の `libraries` に `cmdliner`、`play_oxcaml_domain`、`play_oxcaml_workflow` を指定します。

```ocaml
open Cmdliner
open Play_oxcaml_domain
open Play_oxcaml_workflow

let quote quantity unit_price_cents =
  let line : Order.draft_line = { quantity; unit_price_cents } in
  match Quote_order.run [ line ] with
  | Ok { total_cents; _ } ->
      Printf.printf "%Ld\n" total_cents;
      Ok ()
  | Error (Order.Invalid_quantity _) -> Error "Quantity must be positive."
  | Error (Order.Negative_unit_price _) -> Error "Unit price must be nonnegative."
  | Error (Order.Total_out_of_range _) -> Error "Total exceeds the supported amount."
  | Error Order.Empty_order -> Error "An order must have at least one line."

let required_int64 name doc =
  Arg.(required & opt (some int64) None & info [ name ] ~docv:"N" ~doc)

let quote_cmd =
  let quantity = required_int64 "quantity" "Number of units." in
  let price = required_int64 "unit-price-cents" "Unit price in cents." in
  Cmd.v (Cmd.info "quote" ~doc:"Quote a single order line.")
    Term.(const quote $ quantity $ price)

let () =
  let info = Cmd.info "order-tool" ~version:"0.1.0" ~doc:"Quote an order." in
  exit (Cmd.eval_result (Cmd.group info [ quote_cmd ]))
```

この例では `Cmd.eval_result` の既定値に従い、引数の誤りは `124`、`Error` を返した処理は `123` になります。既存 CLI の `2` を引き継ぐ場合は、`Cmd.eval_value` の結果を既存の終了コードに対応させます。 [評価 API](https://erratique.ch/software/cmdliner/doc/Cmdliner/Cmd/index.html) · [終了コード](https://erratique.ch/software/cmdliner/doc/Cmdliner/Cmd/Exit/index.html)

Cmdliner `2.1.2` で、ネイティブと Node.js 上の Wasm の両方で見積もりの結果、`quote --help=plain`、`--version`、上記2種類のエラーを確認済みです。

## テストと配布

| 確認したいこと | 検査する場所 |
| --- | --- |
| 入力の組み合わせや境界値 | QCheck2 からワークフローを呼びます。この repo では小計・合計、不正な行番号、オーバーフローを検査します。 `just pbt --seed 42` で入力を再現できます。 [プロパティテスト](../test/order_properties.ml) |
| コマンドの使い方と表示 | Dune Cram で実際のコマンドを実行し、出力と終了コードを比較します。`stdout` と `stderr` の区別も仕様にする場合は、それぞれリダイレクトして個別に比較します。`just snapshot` で差分を確認し、`just snapshot-accept` で反映します。 [Cram テスト](https://dune.readthedocs.io/en/stable/reference/dune/cram.html) |
| インストール後のコマンド名 | 配布する際は Dune の `executable` に `public_name` を付け、配布パッケージに所属させます。配布先と同じ条件でインストールし、`PATH` 上のコマンドで `--help` と代表的な処理を試します。 [Dune のパッケージ設定](https://dune.readthedocs.io/en/stable/concepts/package-spec.html#executables) |
