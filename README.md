# play-oxcaml

OCaml と OxCaml の練習用リポジトリです。OCaml の型やモジュール、OxCaml の言語拡張を小さなプログラムで試します。GADT、Effect Handler、Menhir、Jane Street の PPX などの実行手順は [デモ集](docs/demos.md) にあります。

## セットアップ

Apple Silicon の macOS では、Xcode Command Line Tools、初期化済みの opam、Autoconf、Automake、`just` を用意します。初回は opam がコンパイラをソースからビルドします。Apple Silicon の Mac での実測では、ビルド中の `_opam/` が一時的に約 15 GiB に達しました。[公式のインストールガイド](https://oxcaml.org/get-oxcaml/) · [対応プラットフォーム](https://github.com/oxcaml/oxcaml#one-time-setup-for-dev-work-or-installation)

Homebrew で前提ツールを揃える場合は `brew install opam autoconf automake just` を実行します。opam を初めて使う場合は `opam init --bare` で初期化します。

```sh
just setup
just build
just run
```

`just run` は `42` を表示します。`just setup` はプロジェクト専用の `_opam/` に OxCaml `5.4.0-ox9`、Dune `3.22.2+ox`、OCamlFormat `0.29.0+ox`、テスト用の `qcheck-core` `0.91` を導入します。各コマンドが switch を明示するので、シェルの `PATH` を切り替えずに使えます。[OxCaml の opam リポジトリ](https://github.com/oxcaml/opam-repository)

```sh
opam list --switch=. --installed --columns=name,version oxcaml-compiler dune ocamlformat
opam exec --switch=. -- ocamlopt -config
```

## ディレクトリ構成

| ディレクトリ | 内容 |
| --- | --- |
| [`lib/`](lib/) | CLI と各サンプルから使う共通コード。注文のドメインとパイプラインは `lib/domain/` と `lib/workflow/`。 |
| [`bin/`](bin/) | ネイティブ CLI のエントリーポイント。 |
| [`examples/`](examples/) | 言語機能のデモ、Jane Street のライブラリ、[SQLite](docs/demos.md#sqlite-ファイルの読み書き)、並列二乗和、Eio と OpenAPI、Wasm、Why3 のサンプル。 |

## OCaml から見た OxCaml

OxCaml は Jane Street が開発する、性能を重視した OCaml の派生処理系です。既存の OCaml コードや opam・Dune の仕組みを使いながら、言語拡張や最適化を試せます。OxCaml 固有の拡張は実験的で、構文や仕様が変わることがあります。[OxCaml 公式概要](https://oxcaml.org/)

| 概念 | 何を指定・検査できるか |
| --- | --- |
| Modes | 値をどう使えるか。たとえば `local` で値の寿命を制約し、ローカルな値を安全に受け取る関数を書ける。 |
| Kinds / layouts | 型の実行時表現など。たとえば `float#` はポインタを介さずに扱える浮動小数点数で、`float64` はその layout。 |
| Flambda 2 | ネイティブコード向けの最適化器。インライン化などを行い、コンパイラが不要なアロケーションを除ける場合もある。 |

[Modes](https://oxcaml.org/documentation/modes/intro/) · [Kinds](https://oxcaml.org/documentation/kinds/intro/) · [Flambda 2](https://github.com/oxcaml/oxcaml)

## 最初の実験

[`lib/sum.ml`](lib/sum.ml) は `stack_` でローカルなペアを作り、`@ local` の引数を取る `sum_pair` に渡します。`[@nontail]` は、呼び出しが戻るまでペアが有効な領域を保ちます。関数の外にはペアの要素を足した `int` が返ります。[末尾呼び出しとローカル値](https://oxcaml.org/documentation/stack-allocation/reference/#tail-calls)

[`bin/main.ml`](bin/main.ml) がネイティブ用、[`examples/wasm/main.ml`](examples/wasm/main.ml) が Wasm 用のエントリーポイントです。どちらも `lib/` の同じライブラリを呼び出します。

[`test/main.t`](test/main.t) には、`stack_` で作ったペア自体を関数から返すと、コンパイラがリージョン外への持ち出しを拒否する例もあります。`just test` でネイティブ版の出力と型エラーの両方を確認できます。[スタック割り当ての入門](https://oxcaml.org/documentation/stack-allocation/intro/)

プロファイリング、ヒープ割り当ての測定、`[@zero_alloc]` の使い方は [パフォーマンスチューニング](docs/performance.md) にまとめています。

Dune の増分ビルド、共有キャッシュ、テストのカバレッジは [ビルド時間とカバレッジ](docs/build-and-coverage.md) にまとめています。

`just parallel --domains 4` で不変配列の二乗和を複数の Domain で計算できます。 [並列処理のサンプルと計測](docs/performance.md#domain-で並列に二乗和を計算する)

同じサンプルを Node.js 向けに変換する手順は [Wasm ビルド](docs/wasm.md) にあります。

## ドメインとパイプライン

注文の見積もりを例に、CLI から数量と単価（セント）を組にして渡せます。次の入力は2行の小計と合計 `850 cents` を表示します。

```sh
just run quote 2 125 3 200
just run-wasm quote 2 125 3 200
```

| 場所 | 役割 |
| --- | --- |
| [`lib/domain/order.mli`](lib/domain/order.mli) | 入力の `draft_line`、検証済みの `Order.t`、見積もりの `quote`、失敗の `error` を定義する。 |
| [`lib/workflow/quote_order.ml`](lib/workflow/quote_order.ml) | `validate` の成功結果だけを `Result.bind` で `price` に渡す。 |
| [`lib/cli.ml`](lib/cli.ml) | ネイティブと Wasm の共通入口として引数を読み、見積もりかエラーを表示する。 |

`Order.t` は抽象型です。`validate` は1行以上あること、数量が正であること、単価が非負であることを確認してから `Order.t` を返します。`price` は検証済みの注文だけを受け取り、小計や合計が `int64` の範囲を超える場合は行番号付きのエラーを返します。新しい処理をつなぐときも、前の工程が返す型を次の工程の入力に使います。

コマンドの入出力、引数解析の選び方、テストと配布は [CLI 設計](docs/cli.md) にまとめています。

同じワークフローを Eio の HTTP サーバーからも呼び出せます。`just setup-server` の後、`just serve` で起動します。 [サーバーの設計と起動手順](docs/server.md)

OpenAPI の仕様検証、HTTP の契約テスト、ドメインのミューテーションテストは [API とテストの検証](docs/api-testing.md) にまとめています。

## 開発時のチェック

GitHub Actions は `main` への push と Pull Request で、Ubuntu 上の `just check` と `just test-sqlite` を実行します。 [CI の設定](.github/workflows/ci.yml)

| コマンド | 動作 |
| --- | --- |
| `just check` | lint、テスト、整形差分チェックをまとめて実行する。 |
| `just test` | `dune runtest` で PBT と Cram テストを実行する。 |
| `just pbt` | QCheck のプロパティテストを実行する。`--seed` で入力生成を再現できる。 |
| `just snapshot` | `test/snapshot/` の CLI スナップショットを比較する。 |
| `just snapshot-accept` | 直前に検出された `test/snapshot/` の差分を期待値に反映する。 |
| `just test-server` | HTTP の応答、接続のタイムアウト、停止時の動作を検査する。 |
| `just lint` | `dune build --profile dev @all` で型を検査し、有効なコンパイラ警告をエラーにする。 |
| `just fmt` | `dune fmt` で OCaml と Dune のファイルに整形を反映する。 |
| `just fmt-check` | `dune build @fmt` で整形差分を報告し、差分があれば失敗する。 |

### Why3 による検証

Nix（`nix-command` と `flakes` が有効）を用意し、使うソルバーを `PATH` に追加します。既定は Z3 で、macOS では `brew install z3` で導入できます。Alt-Ergo を導入済みなら `just prove alt-ergo` で選べます。 [Alt-Ergo の配布元](https://github.com/OCamlPro/alt-ergo/releases)

```sh
just setup-prove
just prove
```

`just setup-prove` は、固定した nixpkgs から Why3 `1.8.2` を取得します。現在の OxCaml 版 ppxlib と Why3 のビルドに互換性がないため、Why3 は Nix で用意します。`just prove` は毎回 `PATH` 上で選んだソルバーの実行名とバージョンを一時設定に登録し、`examples/proof/` の WhyML ファイルを検証します。 [Why3 のソルバー登録](https://why3.org/doc/manpages.html#the-config-command)

[`examples/proof/sum_bounds.mlw`](examples/proof/sum_bounds.mlw) は、符号付き30ビットの整数を2つ足した数学上の和が、Wasm 版の符号付き31ビット `int` に収まることを証明します。この入力範囲はモデルの事前条件です。実際の [`sum_with_offset`](lib/sum.ml) との対応は別途テストで確認します。

### API ドキュメント

```sh
just setup-doc
just doc
```

`just setup-doc` はプロジェクトの opam switch に、OxCaml `5.4.0-ox9` に対応する odoc のコミットを固定して導入します。OxCaml の opam メタパッケージが旧版を指定しているため、その依存定義もこの switch 内で調整します。 [odoc の ox9 対応](https://github.com/ocaml/odoc/pull/1526)

`just doc` は Dune の `@doc-private` で [`lib/sum.mli`](lib/sum.mli) のシグネチャと説明を HTML に生成します。macOS では `open _build/default/_doc/_html/play_oxcaml_core@*/Play_oxcaml_core/Sum/index.html` で `Sum` のページを開けます。 [Dune のドキュメント生成ガイド](https://dune.readthedocs.io/en/stable/documentation.html)

### テスト

[`test/order_properties.ml`](test/order_properties.ml) は QCheck2 で注文を生成し、参照計算との一致、最初の不正行の報告、金額のオーバーフロー検出、上限ちょうどの金額と単価ゼロの受理を各300件調べます。`just test` では seed `42` を使います。`just pbt` で別の入力を試し、`just pbt --seed 42 --verbose` で seed を指定して再実行できます。 [QCheck の Dune 統合](https://github.com/c-cube/qcheck#usage-from-dune)

[`test/snapshot/order_quote.t`](test/snapshot/order_quote.t) には正常時と異常時の CLI 出力と終了コードを記録しています。出力の変更を反映するときは、`just snapshot` で差分を読み、意図した差分なら `just snapshot-accept` で期待値を更新して再実行します。 [Dune の Cram テスト](https://dune.readthedocs.io/en/stable/reference/dune/cram.html)

OxCaml 製の JavaScript ランタイム Sirocco は、Dune の Cram に CLI の入力と期待出力を記録しています。このプロジェクトでも `test/main.t` で `42` を確認します。意図的に出力を変えたときは、`just test` が出す差分を確認し、`opam exec --switch=. -- dune promote test/main.t` で期待値を更新できます。 [Sirocco の Cram 設定](https://github.com/davesnx/sirocco/blob/6095705a5b4aadefe53b1a38a7ba18c6fa850761/test/dune#L1-L7) · [テスト例](https://github.com/davesnx/sirocco/blob/6095705a5b4aadefe53b1a38a7ba18c6fa850761/test/hello.t#L1-L9)

OxCaml 本体のテストは、ローカル値を関数から返そうとしたときの診断も検査しています。このプロジェクトでは、同じ種類の型エラーを Cram で再現し、コンパイラの終了コードと拒否理由を示す診断の一部を確認します。 [OxCaml 本体の locality テスト](https://github.com/oxcaml/oxcaml/blob/c4aac9393f6763c9697206a972e112eb89bcc244/testsuite/tests/typing-local/local.ml#L1-L28)

### lint と整形

Dune 3.22 の `dev` は、コンパイラ既定で有効な警告に `-warn-error +a` を適用します。この環境では、未使用変数の警告 26 でビルドが失敗することを確認しました。Dune の `@lint` は明示したリンターの実行口で、たとえば Hardcaml Networking は `(lint (pps ppx_js_style))` を宣言しています。 [Dune の既定フラグ](https://github.com/ocaml/dune/blob/df26745e52be99ecdb2ff994feab1eacd858b226/src/dune_rules/ocaml_flags.ml#L54-L74) · [Hardcaml Networking の lint 設定](https://github.com/LeEmperor/hardcaml_networking/blob/857c0fc9aae83fed6307efe9566143fc498c0e8e/lib/dune#L20-L26)

Sirocco と同じように、整形の反映と差分チェックを別コマンドにしています。この環境の Dune では `just fmt` が差分を反映した際にも終了コード `1` を返すので、反映結果は `just fmt-check` で確認できます。OCamlFormat は `justfile` で OxCaml 対応パッケージ `0.29.0+ox` に固定し、`.ocamlformat` で `default` プロファイルを指定します。この配布ビルドは `ocamlformat --version` が `unknown` を返すため、版の確認には `opam list` を使います。 [Sirocco の整形コマンド](https://github.com/davesnx/sirocco/blob/6095705a5b4aadefe53b1a38a7ba18c6fa850761/Makefile#L38-L44) · [OxCaml 版 OCamlFormat の定義](https://github.com/oxcaml/opam-repository/blob/b55228f98b66180813286ab3b6719436efb29529/packages/ocamlformat/ocamlformat.0.29.0%2Box/opam#L27-L58)

### 規模に応じて追加するチェック

| 必要になったこと | 選択肢 |
| --- | --- |
| ライブラリの戻り値や境界条件を検査する | Dune の `(test ...)` でテスト用の実行ファイルを登録する。 [httpz のテスト設定](https://github.com/avsm/httpz/blob/fc8c45336b91ed31b3a3556dd27860621f06b918/test/dune#L1-L3) |
| ライブラリの出力を同じソース内で検査する | `ppx_expect` と `(inline_tests)` を使う。 [S 式のデモと expect test](examples/jane/sexp_demo.ml) |
| モジュールを公開する | `.mli` に型と、呼び出し側が依存する `@ local` などのモードを記述する。 [OxCaml のスタック割り当てリファレンス](https://oxcaml.org/documentation/stack-allocation/reference/) |
| ホットパスのヒープ割り当てを制約する | `[@zero_alloc]` でネイティブコンパイル時に検査し、実行時間や割り当て量はベンチマークで測る。 [OxCaml の割り当て検査](https://oxcaml.org/documentation/miscellaneous-extensions/zero_alloc_check/) |
| opam パッケージを公開する | `opam lint` で `.opam` のメタデータを検査する。 [6666 の CI 設定](https://github.com/gpu004/6666/blob/f75d2851d8be95a6a22ddb4d2953d28133dc1f0c/.github/workflows/tb_ocaml_ci.yml#L27-L54) |
| CI で検査する | `just setup` と `just check` を実行する。対応 OS が増えたら、Quiver のように macOS・Linux それぞれでビルドとテストを行う。 [Quiver の CI 設定](https://github.com/jongleb/quiver/blob/bb7a074fd892409abb325a8d5222aeb6c0832c60/.github/workflows/ci.yml#L13-L35) |
