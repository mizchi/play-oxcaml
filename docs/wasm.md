# OxCaml から Wasm をビルドする

Wasm_of_ocaml は `ocamlc` が出力する OCaml バイトコードを、JavaScript 環境向けの WebAssembly に変換します。[`examples/wasm/main.ml`](../examples/wasm/main.ml) は、`stack_` と `@ local` を使う [`lib/sum.ml`](../lib/sum.ml) を呼び出します。 [Wasm_of_ocaml の概要](https://ocsigen.org/js_of_ocaml/latest/js_of_ocaml/wasm_overview.html) · [Dune の Wasm ガイド](https://dune.readthedocs.io/en/stable/wasmoo.html)

## セットアップと実行

Binaryen 119 以上と Node.js 24 を用意します。macOS で Binaryen を導入する場合は `brew install binaryen` を実行します。 [Wasm_of_ocaml のインストール要件](https://ocsigen.org/js_of_ocaml/latest/js_of_ocaml/install.html#webassembly-compiler)

複数の Binaryen がある環境では、`wasm-opt --version` で `PATH` 上の版を確認します。動作確認には Binaryen `133` と Node.js `24.22.2` を使いました。

```sh
just setup
just setup-wasm
just run-wasm
```

`just setup-wasm` はプロジェクトの opam switch に `wasm_of_ocaml-compiler.6.4.1+ox` を入れます。`just run-wasm` はビルド後に Node.js でローダーを実行し、`42` を表示します。ビルドだけなら `just wasm` を使います。 [OxCaml 対応版のパッケージ定義](https://github.com/oxcaml/opam-repository/blob/main/packages/wasm_of_ocaml-compiler/wasm_of_ocaml-compiler.6.4.1%2Box/opam)

## Dune のターゲットと生成物

```sh
mkdir -p _build
opam exec --switch=. -- dune build --profile wasm \
  --build-dir "$PWD/_build/wasm" ./examples/wasm/main.bc.wasm.js
node _build/wasm/default/examples/wasm/main.bc.wasm.js
```

`_build/wasm/default/examples/wasm/main.bc.wasm.js` が JavaScript ローダーで、Wasm モジュールは隣の `main.bc.wasm.assets/` に入ります。別の場所から実行する場合も、この2つを同じディレクトリに配置します。 [Dune の executable リファレンス](https://dune.readthedocs.io/en/stable/reference/dune/executable.html)

[`examples/wasm/dune`](../examples/wasm/dune) は Wasm 専用の実行ファイルを `wasm` プロファイルで有効にします。`just build` と `just check` は通常の開発プロファイルで [`bin/dune`](../bin/dune) のネイティブ実行ファイルをビルドします。

Wasm での実行時間やメモリ使用量は、実際に使う JavaScript エンジン上で測ります。`[@zero_alloc]` の検査と割り当て量の実測は、[ネイティブビルドの性能リファレンス](performance.md) に手順があります。
