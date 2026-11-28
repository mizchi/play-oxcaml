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

`just run` は `42` を表示します。`just setup` は公式の OxCaml opam リポジトリから OxCaml `5.4.0-ox9` と Dune `3.22.2+ox` をプロジェクト専用の `_opam/` に導入します。各コマンドが switch を明示するので、シェルの `PATH` を切り替えずに使えます。[OxCaml の opam リポジトリ](https://github.com/oxcaml/opam-repository)

```sh
opam list --switch=. --installed --columns=name,version oxcaml-compiler dune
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

手元で寿命の検査を試すには、`sum_with_offset` の最後の式を `pair` に置き換え、末尾の `let () = ...` を外して `just build` を実行します。コンパイラが `pair` のリージョン外への持ち出しを拒否します。[スタック割り当ての入門](https://oxcaml.org/documentation/stack-allocation/intro/)
