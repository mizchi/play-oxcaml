# play-oxcaml

OxCaml の言語拡張を小さなプログラムで試すプロジェクトです。

## セットアップ

Apple Silicon の macOS では、Xcode Command Line Tools、初期化済みの opam、Autoconf、Automake、`just` を用意します。初回は opam がコンパイラをソースからビルドします。Apple Silicon の Mac での実測では、ビルド中の `_opam/` が一時的に約 15 GiB に達しました。[公式のインストールガイド](https://oxcaml.org/get-oxcaml/) · [対応プラットフォーム](https://github.com/oxcaml/oxcaml#one-time-setup-for-dev-work-or-installation)

Homebrew で前提ツールを揃える場合は `brew install opam autoconf automake just` を実行します。opam を初めて使う場合は `opam init --bare` で初期化します。

```sh
just setup
just build
just run
```

`just run` は `42` を表示します。`just setup` は公式の OxCaml opam リポジトリから OxCaml `5.4.0-ox9`、Dune `3.22.2+ox`、OCamlFormat `0.29.0+ox` をプロジェクト専用の `_opam/` に導入します。各コマンドが switch を明示するので、シェルの `PATH` を切り替えずに使えます。[OxCaml の opam リポジトリ](https://github.com/oxcaml/opam-repository)

```sh
opam list --switch=. --installed --columns=name,version oxcaml-compiler dune ocamlformat
opam exec --switch=. -- ocamlopt -config
```

## OCaml から見た OxCaml

OxCaml は Jane Street が開発する、性能を重視した OCaml の派生処理系です。既存の OCaml コードや opam・Dune の仕組みを使いながら、言語拡張や最適化を試せます。OxCaml 固有の拡張は実験的で、構文や仕様が変わることがあります。[OxCaml 公式概要](https://oxcaml.org/)

| 概念 | 何を指定・検査できるか |
| --- | --- |
| Modes | 値をどう使えるか。たとえば `local` で値の寿命を制約し、ローカルな値を安全に受け取る関数を書ける。 |
| Kinds / layouts | 型の実行時表現など。たとえば `float#` はポインタを介さずに扱える浮動小数点数で、`float64` はその layout。 |
| Flambda 2 | ネイティブコード向けの最適化器。インライン化などを行い、コンパイラが不要なアロケーションを除ける場合もある。 |

[Modes](https://oxcaml.org/documentation/modes/intro/) · [Kinds](https://oxcaml.org/documentation/kinds/intro/) · [Flambda 2](https://github.com/oxcaml/oxcaml)

## 最初の実験

[`main.ml`](main.ml) は `stack_` でローカルなペアを作り、`@ local` の引数を取る `sum_pair` に渡します。`[@nontail]` は、呼び出しが戻るまでペアが有効な領域を保ちます。関数の外にはペアの要素を足した `int` が返ります。[末尾呼び出しとローカル値](https://oxcaml.org/documentation/stack-allocation/reference/#tail-calls)

[`main.t`](main.t) には、`stack_` で作ったペア自体を関数から返すと、コンパイラがリージョン外への持ち出しを拒否する例もあります。`just test` で出力と型エラーの両方を確認できます。[スタック割り当ての入門](https://oxcaml.org/documentation/stack-allocation/intro/)

## 開発時のチェック

| コマンド | 動作 |
| --- | --- |
| `just check` | lint、テスト、整形差分チェックをまとめて実行する。 |
| `just test` | `dune runtest` で Cram テストを実行する。 |
| `just lint` | `dune build --profile dev @all` で型を検査し、有効なコンパイラ警告をエラーにする。 |
| `just fmt` | `dune fmt` で OCaml と Dune のファイルに整形を反映する。 |
| `just fmt-check` | `dune build @fmt` で整形差分を報告し、差分があれば失敗する。 |

### テスト

OxCaml 製の JavaScript ランタイム Sirocco は、Dune の Cram に CLI の入力と期待出力を記録しています。このプロジェクトでも `main.t` で `42` を確認します。意図的に出力を変えたときは、`just test` が出す差分を確認し、`opam exec --switch=. -- dune promote main.t` で期待値を更新できます。 [Sirocco の Cram 設定](https://github.com/davesnx/sirocco/blob/6095705a5b4aadefe53b1a38a7ba18c6fa850761/test/dune#L1-L7) · [テスト例](https://github.com/davesnx/sirocco/blob/6095705a5b4aadefe53b1a38a7ba18c6fa850761/test/hello.t#L1-L9)

OxCaml 本体のテストは、ローカル値を関数から返そうとしたときの診断も検査しています。このプロジェクトでは、同じ種類の型エラーを Cram で再現し、コンパイラの終了コードと拒否理由を示す診断の一部を確認します。 [OxCaml 本体の locality テスト](https://github.com/oxcaml/oxcaml/blob/c4aac9393f6763c9697206a972e112eb89bcc244/testsuite/tests/typing-local/local.ml#L1-L28)

### lint と整形

Dune 3.22 の `dev` は、コンパイラ既定で有効な警告に `-warn-error +a` を適用します。この環境では、未使用変数の警告 26 でビルドが失敗することを確認しました。Dune の `@lint` は明示したリンターの実行口で、たとえば Hardcaml Networking は `(lint (pps ppx_js_style))` を宣言しています。 [Dune の既定フラグ](https://github.com/ocaml/dune/blob/df26745e52be99ecdb2ff994feab1eacd858b226/src/dune_rules/ocaml_flags.ml#L54-L74) · [Hardcaml Networking の lint 設定](https://github.com/LeEmperor/hardcaml_networking/blob/857c0fc9aae83fed6307efe9566143fc498c0e8e/lib/dune#L20-L26)

Sirocco と同じように、整形の反映と差分チェックを別コマンドにしています。この環境の Dune では `just fmt` が差分を反映した際にも終了コード `1` を返すので、反映結果は `just fmt-check` で確認できます。OCamlFormat は `justfile` で OxCaml 対応パッケージ `0.29.0+ox` に固定し、`.ocamlformat` で `default` プロファイルを指定します。この配布ビルドは `ocamlformat --version` が `unknown` を返すため、版の確認には `opam list` を使います。 [Sirocco の整形コマンド](https://github.com/davesnx/sirocco/blob/6095705a5b4aadefe53b1a38a7ba18c6fa850761/Makefile#L38-L44) · [OxCaml 版 OCamlFormat の定義](https://github.com/oxcaml/opam-repository/blob/b55228f98b66180813286ab3b6719436efb29529/packages/ocamlformat/ocamlformat.0.29.0%2Box/opam#L27-L58)

### 規模に応じて追加するチェック

| 必要になったこと | 選択肢 |
| --- | --- |
| ライブラリの戻り値や境界条件を検査する | Dune の `(test ...)` でテスト用の実行ファイルを登録する。 [httpz のテスト設定](https://github.com/avsm/httpz/blob/fc8c45336b91ed31b3a3556dd27860621f06b918/test/dune#L1-L3) |
| ライブラリの複数行の出力を期待値として管理する | `ppx_expect` と `(inline_tests)` を使う。 [Quiver の expect テスト設定](https://github.com/jongleb/quiver/blob/bb7a074fd892409abb325a8d5222aeb6c0832c60/test/expect/dune#L14-L18) |
| モジュールを公開する | `.mli` に型と、呼び出し側が依存する `@ local` などのモードを記述する。 [OxCaml のスタック割り当てリファレンス](https://oxcaml.org/documentation/stack-allocation/reference/) |
| ホットパスのヒープ割り当てを制約する | `[@zero_alloc]` でネイティブコンパイル時に検査し、実行時間や割り当て量はベンチマークで測る。 [OxCaml の割り当て検査](https://oxcaml.org/documentation/miscellaneous-extensions/zero_alloc_check/) |
| opam パッケージを公開する | `opam lint` で `.opam` のメタデータを検査する。 [6666 の CI 設定](https://github.com/gpu004/6666/blob/f75d2851d8be95a6a22ddb4d2953d28133dc1f0c/.github/workflows/tb_ocaml_ci.yml#L27-L54) |
| CI で検査する | `just setup` と `just check` を実行する。対応 OS が増えたら、Quiver のように macOS・Linux それぞれでビルドとテストを行う。 [Quiver の CI 設定](https://github.com/jongleb/quiver/blob/bb7a074fd892409abb325a8d5222aeb6c0832c60/.github/workflows/ci.yml#L13-L35) |
