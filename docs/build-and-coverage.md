# Dune のビルド時間とカバレッジ

## 普段のビルドを速くする

編集している機能のターゲットだけを指定し、同じプロファイルとビルドディレクトリで繰り返します。たとえば CLI を変更したら `opam exec --switch=. -- dune build ./bin/main.exe`、注文のプロパティを変更したら `just pbt --seed 42` を使えます。必要な時点で `just check` を実行すると、`@all` のコンパイル、テスト、整形の差分をまとめて検査できます。

ビルドの出力は `_build/` に集約しています。通常のネイティブ版は既定の `_build/default/` を使い、Wasm、サーバー、Jane Street のデモ、並列ベンチマークは `_build/wasm/`、`_build/server/`、`_build/demos/`、`_build/parallel/` にそれぞれ増分ビルドを保持します。Dune にネストしたビルドディレクトリを指定するときは、先に親ディレクトリを作り、絶対パスで渡します。 [Dune のビルドディレクトリと並列度](https://github.com/ocaml/dune/blob/main/doc/usage.rst#custom-build-directory)

```sh
mkdir -p _build
opam exec --switch=. -- dune build --profile wasm \
  --build-dir "$PWD/_build/wasm" ./examples/wasm/main.bc.wasm.js
node _build/wasm/default/examples/wasm/main.bc.wasm.js
```

`dune clean` は既定の `_build/` ごと削除します。Wasm の出力だけを作り直す場合は `dune clean --build-dir "$PWD/_build/wasm"` で対象を指定できます。

| 変えたいこと | 確認方法 |
| --- | --- |
| コードを保存してすぐコンパイル結果を見たい | `dune build -w ./bin/main.exe` で対象を監視します。 |
| ビルド中の CPU 使用率やメモリを抑えたい | `-j 2` または `DUNE_JOBS=2` で同時に走るジョブ数を設定し、総時間も比較します。 |
| ビルドディレクトリを作り直すときに成果物を再利用したい | `--cache=enabled` で共有キャッシュを試します。実際にコンパイラの実行が省かれたかは `dune trace commands` で確認できます。 |
| 時間のかかる工程を絞りたい | `--trace-file` でログを採り、`dune trace cat --chrome-trace` で変換します。コンパイラ、PPX、Menhir、リンクの時間と実行順を確認できます。 |

共有キャッシュの置き場所は `DUNE_CACHE_ROOT` で指定できます。キャッシュとビルド先が別ファイルシステムなら `--cache-storage-mode=copy` を使います。キャッシュのディスク使用量は `dune cache size` で確認できます。 [Dune の共有キャッシュ](https://dune.readthedocs.io/en/stable/reference/caches.html) · [Dune のトレース](https://dune.readthedocs.io/en/stable/advanced/profiling-dune.html)

## ビルド時間の実測

Apple M5、OxCaml `5.4.0-ox9`、Dune `3.22.2+ox` で、ネイティブ CLI、デモ、注文のプロパティテスト実行ファイルの3つをビルドしました。`dev` プロファイル、`-j 2`、hyperfine `2.0.0` で、各2回ウォームアップして12回測定しています。プロジェクトの依存はセットアップ済みです。

| 状態 | 実時間の平均 ± 標準偏差 |
| --- | ---: |
| 出力なし、共有キャッシュ無効 | 1,441 ± 366 ms |
| 出力を保持、差分なし | 50 ± 13 ms |
| 出力を削除し、同じパスへ共有キャッシュから復元 | 146 ± 16 ms |

`examples/main.exe` だけをトレースした予備計測では、`dune trace commands` の出力は初回と別パスへのビルドで41行、`--cache=enabled` で同じパスに復元したときは1行でした。`enabled-except-user-rules` では同じパスでも41行でした。キャッシュの効き方を比べる際は、ビルドパスと設定を記録します。時間にはばらつきがあるので、細かな時間差を判断するときは測定回数を増やします。

以下のコマンドは専用の一時ディレクトリを使い、`_build/build-metrics/` に計測結果とトレースを出力します。

```sh
opam exec --switch=. -- sh -eu <<'SH'
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export DUNE_CACHE_ROOT="$work/cache"
out="$PWD/_build/build-metrics"
mkdir -p "$out"

targets='./bin/main.exe ./examples/main.exe ./test/order_properties.exe'
dune build -j 2 --profile dev --build-dir "$work/warm" --cache=disabled $targets
dune build -j 2 --profile dev --build-dir "$work/cached" --cache=enabled $targets

hyperfine --warmup 2 --runs 12 --metrics time_wall_clock:ms,time_cpu:ms \
  --export-json "$out/benchmark.json" \
  --prepare "dune clean --build-dir '$work/cold' && dune clean --build-dir '$work/cached'" \
  -n cold "dune build -j 2 --profile dev --build-dir '$work/cold' --cache=disabled $targets" \
  -n warm "dune build -j 2 --profile dev --build-dir '$work/warm' --cache=disabled $targets" \
  -n restored "dune build -j 2 --profile dev --build-dir '$work/cached' --cache=enabled $targets"

dune build -j 2 --profile dev --cache=disabled --build-dir "$work/traced" \
  --trace-file "$work/trace.csexp" $targets
dune trace cat --trace-file "$work/trace.csexp" --chrome-trace > "$out/trace.json"
dune trace commands --trace-file "$work/trace.csexp" > "$out/commands.txt"
SH
```

## カバレッジを計測する

OCaml で Bisect_ppx を使う場合は、測りたいライブラリだけに `(instrumentation (backend bisect_ppx))` を付けます。`dune runtest --instrument-with bisect_ppx --force` でテストを再実行すると、実行された計測点が `.coverage` ファイルに記録されます。毎回新しい計測用ディレクトリを作ると、前回のデータが混ざりません。タイミング計測には通常ビルドを使います。 [Bisect_ppx の Dune 統合](https://github.com/aantron/bisect_ppx#using-bisect_ppx-with-dune)

このプロジェクトの OxCaml switch では、`bisect_ppx.2.8.3` が要求する `ppxlib < 0.36.0` とコンパイラの組み合わせが opam で解決できませんでした。移植可能な `lib/domain/` と `lib/workflow/` を一時ディレクトリへコピーし、固定した nixpkgs の OCaml `5.5.2` と Bisect_ppx `2.8.3` で計測できます。既存の QCheck を seed `42` で実行します。 [Bisect_ppx 2.8.3 の依存条件](https://opam.ocaml.org/packages/bisect_ppx/bisect_ppx.2.8.3/)

```sh
nix develop --max-jobs 2 --cores 2 --impure --expr '
  let
    pkgs = (builtins.getFlake "github:NixOS/nixpkgs/d5cc6833999746cffdfe0598f7bc801a57b887a9").legacyPackages.${builtins.currentSystem};
    ocaml = pkgs.ocamlPackages;
  in pkgs.mkShell {
    packages = [ pkgs.dune_3 ocaml.ocaml ocaml.findlib ocaml.ppxlib
                 ocaml.bisect_ppx ocaml.qcheck-core ];
  }' --command /bin/sh -eu <<'SH'
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
report="$PWD/_build/coverage-domain"
mkdir -p "$report" "$work/lib" "$work/test" "$work/raw"
cp dune-project "$work/"
cp -R lib/domain lib/workflow "$work/lib/"
cp test/dune test/order_properties.ml "$work/test/"

cat > "$work/lib/domain/dune" <<'DUNE'
(library
 (name play_oxcaml_domain)
 (instrumentation (backend bisect_ppx)))
DUNE
cat > "$work/lib/workflow/dune" <<'DUNE'
(library
 (name play_oxcaml_workflow)
 (libraries play_oxcaml_domain)
 (instrumentation (backend bisect_ppx)))
DUNE

cd "$work"
ocamlopt -version
dune --version
dune build -j 2 --instrument-with bisect_ppx ./test/order_properties.exe
BISECT_FILE="$work/raw/bisect-" ./_build/default/test/order_properties.exe --seed 42
bisect-ppx-report summary --per-file --coverage-path "$work/raw" > "$report/summary.txt"
bisect-ppx-report html --coverage-path "$work/raw" -o "$report"
cat "$report/summary.txt"
test -s "$report/index.html"
SH
```

HTML は `_build/coverage-domain/index.html` に生成されます。今回の結果は `lib/domain/order.ml` が17/18点、`lib/workflow/quote_order.ml` が2/2点で、**計19/20点（95%）**でした。QCheck が生成する注文は空リストを含まないので、`Empty_order` の分岐が未訪問です。この分岐の実際の CLI 出力は既存の Cram スナップショットで検査しています。 [QCheck の入力生成](../test/order_properties.ml) · [空の注文のスナップショット](../test/snapshot/order_quote.t)
