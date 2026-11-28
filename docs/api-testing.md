# OpenAPI とミューテーションテスト

[`examples/server/openapi/quote.yaml`](../examples/server/openapi/quote.yaml) は、Eio サーバーの `GET /quote` の契約です。`quantity` と `unit_price_cents` は OpenAPI の `int64` で表し、数量は正、単価は非負とします。個々の引数が範囲内でも、積が `Int64.max_int` を超えると `400` を返します。 [OpenAPI の int64 定義](https://spec.openapis.org/registry/format/int64)

## 仕様書と HTTP の検証

Node.js 24、pnpm、uv、Python 3 を使います。`just setup-openapi` は Redocly CLI `2.84.0` と Schemathesis `4.34.4` をそれぞれの実行キャッシュに用意します。実サーバーを使う検証の前に `just setup-server` を実行します。

| コマンド | 検証する対象 |
| --- | --- |
| `just lint-openapi` | Redocly CLI の `spec` ルールで OpenAPI 文書の構造を検証する。 [Redocly の lint](https://redocly.com/docs/cli/commands/lint) |
| `just doc-openapi` | 同じ文書から `_build/api/openapi.html` を生成する。 [Redocly の build-docs](https://redocly.com/docs/cli/commands/build-docs) |
| `just test-openapi` | 仕様の lint 後にローカルサーバーを起動し、Schemathesis でステータス、Content-Type、本文のスキーマ、不正入力の拒否を検証する。 [Schemathesis の検証項目](https://schemathesis.readthedocs.io/en/stable/reference/cli/) |

Schemathesis は仕様の例と生成した正常・異常入力を使います。`text/plain` の本文はフックで UTF-8 文字列に変換し、OpenAPI のパターンと照合します。テスト用サーバーはループバックの一時ポートで待ち受け、テスト終了後に停止します。 [テキスト本文のフック](../test/openapi_hooks.py)

`Int64.max_int` ちょうどとその直後の値、掛け算のオーバーフローは `just test-server` で実際の HTTP 応答を検査します。 [統合テスト](../test/server_test.py)

## ドメインのミューテーションテスト

`just mutation` は `lib/domain/order.ml` とテストに必要なファイルを一時ディレクトリにコピーし、無変更の状態で QCheck を実行します。続けて各変異を1つずつ適用し、プロジェクトの OxCaml で再ビルドして、同じ seed `42` で QCheck を実行します。

`KILLED` はテストが変異を検出した状態です。`SURVIVED` が残るとコマンドは失敗します。コンパイルの失敗や変異箇所の不一致もエラーとして扱います。変異は数量・単価の検証、小計と累計、出力順、オーバーフローに絞っています。変異を追加するときは、対象の式が1箇所だけ一致するように記述します。 [変異と実行スクリプト](../tools/mutation_test.py)

OCaml 向けの Mutaml `0.4` も試しました。現行の OxCaml switch では依存する `ppx_deriving_yojson` のビルド時に構文木の `Ptyp_var` の形が合わなかったため、今回はソース変異を明示する実装にしています。 [Mutaml の適用方法](https://ocaml.org/p/mutaml/0.4/README.html)
