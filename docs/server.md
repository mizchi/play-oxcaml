# Eio で組む非同期サーバー

OCaml 5 系で I/O の多いサーバーを新規に書くなら、Eio は有力な候補です。I/O の待ちは fiber を中断して他の処理に実行を譲ります。

ハンドラーでは通常の関数呼び出しの形で読み書きでき、子 fiber とリソースの寿命を `Switch` でまとめられます。使う DB ドライバーや HTTP クライアントが Lwt・Async 前提なら、その対応状況もランタイムを選ぶ材料になります。 [Eio の設計と Lwt 連携](https://github.com/ocaml-multicore/eio#motivation)

## HTTP とドメインの境界

このプロジェクトのネイティブサーバーは、HTTP リクエストを `Order.draft_line` に変換します。`Quote_order.run` が入力を検証して見積もりを返し、HTTP ハンドラーが結果をステータスとレスポンス本文に変換します。CLI と Wasm が呼んでいるワークフローを共有できます。 [注文の型](../lib/domain/order.mli) · [見積もりのパイプライン](../lib/workflow/quote_order.ml)

| 場所 | 役割 |
| --- | --- |
| `examples/server/` | `Eio_main.run` で起動し、HTTP のルーティング、デコード、レスポンス、ログを扱います。`Eio.Stdenv` からネットワークや時計を取り出し、使う処理へ渡します。 |
| `lib/workflow/` | 検証と業務処理を `Result` でつなぎます。DB 等が必要になったら、保存・検索などの操作を引数で受け取ります。 |
| `lib/domain/` | 注文の型、不変条件、価格計算を定義します。現在の PBT はワークフローを直接呼びます。 |

Eio は I/O と並行処理を担当します。HTTP/1.1 を始めるなら `cohttp-eio` を重ねると、リクエストの解析とレスポンスの書き込みをライブラリに任せられます。 [Cohttp_eio.Server](https://ocaml.org/p/cohttp-eio/6.3.0/doc/cohttp-eio/Cohttp_eio/Server/index.html)

## 並行処理の範囲と終了条件

| 場面 | 設計 |
| --- | --- |
| サーバー起動 | リスナーをサーバーの `Switch.run` に結び付けます。`Eio.Net.run_server` が接続を並行に処理し、各接続で `Cohttp_eio.Server.callback` を使います。 |
| リクエスト内で独立した I/O を並行に実行 | `Fiber.pair` で両方の結果を待ちます。リクエスト中に開く接続などはリクエスト用の `Switch.run` に結び付け、処理が終わると解放します。 |
| 入力や外部サービスの待ち時間 | `Eio.Stdenv.mono_clock` と `Eio.Time.Timeout` で期限を設定します。HTTP ヘッダー、本文の読み取り、下流への I/O、レスポンス書き込みのうち、どこを囲むかを決めます。ハンドラーの中だけに期限を置くと、ハンドラーの前後の通信はその対象外です。 |
| 負荷が高いとき | 接続数は `max_connections` で抑え、本文サイズと DB・外部 API への同時実行数にも上限を置きます。待ち行列を使うなら容量を決め、満杯で待たせるか `503` 等ですぐ返すかを選びます。 |
| サーバー停止 | `~stop` に渡した promise を resolve して新規接続の accept を止め、既存接続を待ちます。keep-alive などで待ちが延びるので、停止猶予を超えたらサーバーの fiber をキャンセルする設計にします。 |

`Switch.run` は正常時に子 fiber の終了を待ちます。捕捉されなかった例外があると、同じスコープ内の処理をキャンセルします。

HTTP に変換する例外を明示し、`Eio.Cancel.Cancelled` はそのまま伝播させます。 [Switch](https://ocaml-multicore.github.io/eio/eio/Eio/Switch/index.html) · [タイムアウト](https://ocaml-multicore.github.io/eio/eio/Eio/Time/Timeout/index.html) · [接続上限と停止](https://ocaml-multicore.github.io/eio/eio/Eio/Net/index.html#running-servers)

1 domain でも、I/O 待ちの多い複数の接続を扱えます。同じ domain に長い CPU 処理やブロッキング I/O があると、他の fiber が進めません。まず処理時間を測り、CPU が詰まるなら `Eio.Executor_pool` などで別 domain に処理を渡します。複数 domain で共有する可変状態には同期が必要です。 [Eio のマルチコアガイド](https://github.com/ocaml-multicore/eio/blob/main/doc/multicore.md)

## サンプルを動かす

`just setup` を済ませたプロジェクトで実行します。

```sh
just setup-server
just serve
```

`127.0.0.1:8080` で待ち受けます。別のポートを使うなら `just serve --port 8081`、OS に割り当てさせるなら `just serve --port 0` を使います。起動時にポートを表示します。

```sh
curl 'http://127.0.0.1:8080/quote?quantity=2&unit_price_cents=125'
# 250
```

[HTTP ハンドラー](../examples/server/quote_http.ml) は1行の見積もりを返し、不正な入力には `400`、未定義のパスには `404`、`/quote` の GET 以外には `405` を返します。リクエストの本文は受け付けず、1回応答した時点で接続を閉じます。

[サーバーの起動と停止](../examples/server/main.ml) は接続数を64、読み取りバッファを16 KiB、接続の寿命を5秒に制限します。`Ctrl+C` または `SIGTERM` で新規接続の受け付けを止め、既存接続には完了まで最大1秒の猶予を与えます。

## テストと導入

ドメインの性質は既存の QCheck で調べ、HTTP のテストではループバック上でステータス・本文・ヘッダーを確認します。I/O の差し替えには `Eio_mock` を使えます。タイムアウトにはモックの時計、接続切断や停止には実際のソケットを使うと、テスト対象が明確になります。 [既存の PBT](../test/order_properties.ml) · [Eio のモック](https://github.com/ocaml-multicore/eio#testing-with-mocks)

実際の HTTP 接続と停止を確認するには、Python 3 を用意して `just test-server` を実行します。ステータス・本文・ヘッダーに加え、ヘッダーの読み取り途中の接続が他の応答を妨げないこと、その接続が期限切れや停止で閉じることを確認します。 [HTTP の統合テスト](../test/server_test.py)

`just setup-server` はプロジェクトの OxCaml switch に `eio_main.1.7` と `cohttp-eio.6.3.0` を導入します。サーバーは Dune の `server` プロファイルと `_build/server/` を使います。
