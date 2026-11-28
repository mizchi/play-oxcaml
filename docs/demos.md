# OCaml / OxCaml のデモ

`just demo` は7つのデモを順に実行します。`just demo --list` で名前を確認でき、`just demo effects` のように1つだけ実行できます。`just setup` で入る Menhir と、OxCaml `5.4.0-ox9` の標準ライブラリを使います。

| デモ | 試せること |
| --- | --- |
| `gadt` | `int t` と `bool t` を構文木の型として使います。比較式は `bool t` になり、足し算の引数に使うとコンパイラが拒否します。 [コード](../examples/typed_expr.ml) · [OCaml の GADT](https://ocaml.org/manual/5.4/gadts-tutorial.html) |
| `modules` | ファンクタで文字列の正規化方法を渡し、第一級モジュールで集計器を実行時に選びます。同じ単語列でも大文字・小文字の扱いで結果が変わります。 [コード](../examples/modules_demo.ml) · [第一級モジュール](https://ocaml.org/manual/5.4/firstclassmodules.html) |
| `effects` | 同じ計算に別々のハンドラーを与え、税率の取得とイベントの記録を差し替えます。OxCaml の `Effect.Safe.perform` はハンドラーから渡された `local` トークンを使います。 [コード](../examples/effects_demo.ml) · [OCaml の Effect Handler](https://ocaml.org/manual/5.4/effects.html) |
| `products` | 内包表記で奇数の平方を作り、件数と総和をラベル付き非ボックスタプルで返します。集計ループの `[@zero_alloc]` をコンパイラが検査します。 [コード](../examples/products_demo.ml) · [非ボックス積型](https://oxcaml.org/documentation/unboxed-types/intro/#unboxed-products) |
| `nullable` | `or_null` の `This` と `Null` で検索結果を表します。既存の文字列を返すときに `Some` 相当のブロックを作らずに済みます。 [コード](../examples/nullable_demo.ml) · [`or_null` の表現](https://oxcaml.org/documentation/unboxed-types/or-null/) |
| `locality` | `exclave_` と `stack_` で呼び出し元のリージョンに値を作ります。`once` を指定したコールバックを2回呼ぶコードが拒否される例もあります。 [コード](../examples/locality_demo.ml) · [OxCaml のリージョン](https://oxcaml.org/documentation/stack-allocation/reference/) |
| `calc` | `ocamllex` と Menhir で式を解析し、`gadt` と同じ構文木に変換します。`2+3*4` と `(2+3)*4` で優先順位の違いが分かります。 [字句解析](../examples/calc_lexer.mll) · [文法](../examples/calc_parser.mly) · [Dune の Menhir 統合](https://dune.readthedocs.io/en/stable/reference/dune/menhir.html) |

電卓には式を直接渡せます。

```sh
just demo calc '10 * (2 + 3)'
```

## Jane Street のライブラリと PPX

```sh
just setup-demos
just demo-jane
just test-demos
```

- **Base・S 式・`ppx_expect`**。`Base.List.dedup_and_sort` で拡張名を正規化します。`[@@deriving sexp]` で生成された変換関数で設定値を往復させ、`let%expect_test` が同じファイル内の期待値と出力を比較します。 [コード](../examples/jane/sexp_demo.ml) · [`ppx_expect`](https://github.com/janestreet/ppx_expect)
- **`Capsule.Owned`**。可変レコードを保持するカプセルを `Domain.Safe.spawn` で別の Domain に渡します。ワーカーが所有権を消費して中身を取り出し、値を `2` から `5` に更新します。 [コード](../examples/jane/capsule_demo.ml) · [Capsule とモード](https://oxcaml.org/documentation/parallelism/capsules/)

`just setup-demos` は Jane Street のパッケージを同じ preview `v0.18~preview.133.03+642` に揃えます。これらのデモとインラインテストは Dune の `demos` プロファイルで実行します。

## SQLite ファイルの読み書き

SQLite `3.24` 以上のライブラリと、`pkg-config --modversion sqlite3` で取得できる開発用メタデータを用意します。`just setup-sqlite` は OxCaml の opam switch に `sqlite3.5.4.2` を導入します。 [SQLite3 OCaml のビルド要件](https://github.com/mmottl/sqlite3-ocaml#build-issues) · [SQLite の UPSERT](https://www.sqlite.org/lang_upsert.html)

```sh
just setup-sqlite
just demo-sqlite _build/demo.sqlite3 set greeting 'こんにちは'
just demo-sqlite _build/demo.sqlite3 get greeting
just test-sqlite
```

`set` は指定したファイルにテーブルを作り、キーがあれば値を更新します。`get` はファイルを読み取り専用で開き、値を表示します。未登録のキーは終了コード `1` になります。両方の SQL でキーや値をパラメーターとしてバインドします。 [サンプル](../examples/sqlite/main.ml) · [ファイルへの永続化テスト](../examples/sqlite/persistence.t)

## デモを増やすとき

機能の実装は `examples/` のモジュールに置き、`main.ml` に名前と実行関数を登録します。結果とコンパイラが拒否する例は `test/demos/features.t` で確認します。ライブラリ固有の動作や PPX の出力は、対応するライブラリと同じ場所のインラインテストで確認します。 [デモの一覧](../examples/main.ml) · [Cram テスト](../test/demos/features.t)
