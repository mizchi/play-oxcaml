oxcaml := "oxcaml-compiler.5.4.0-ox9"
dune := "dune.3.22.2+ox"
ocamlformat := "ocamlformat.0.29.0+ox"
qcheck_core := "qcheck-core.0.91"
jane_version := "v0.18~preview.133.03+642"
demos_build := "_build/demos"
sqlite3 := "sqlite3.5.4.2"
sqlite_build := "_build/sqlite"
wasm_of_ocaml := "wasm_of_ocaml-compiler.6.4.1+ox"
wasm_build := "_build/wasm"
parallel_build := "_build/parallel"
parallel_exe := parallel_build + "/default/examples/parallel/main.exe"
eio_main := "eio_main.1.7"
cohttp_eio := "cohttp-eio.6.3.0"
server_build := "_build/server"
api_spec := "examples/server/openapi/quote.yaml"
api_build := "_build/api"
redocly := "REDOCLY_TELEMETRY=off REDOCLY_SUPPRESS_NOTIFICATIONS=true pnpm --package=@redocly/cli@2.84.0 dlx redocly"
schemathesis := "uvx --python 3.13 --from schemathesis==4.34.4 schemathesis"
odoc_version := "3.2.2+ox"
odoc_source := "git+https://github.com/ocaml/odoc.git#851fc1c85c676c24d782fa7d6b06d8c9e9b40320"
why3_source := "github:NixOS/nixpkgs/d5cc6833999746cffdfe0598f7bc801a57b887a9#why3"
why3_toolchain := ".why3-toolchain"
why3 := why3_toolchain + "/bin/why3"

default:
    @just --list

setup:
    #!/bin/sh
    set -eu
    if [ ! -d _opam ]; then
        opam switch create . --yes --no-switch --packages={{ oxcaml }} \
            --repos=ox=git+https://github.com/oxcaml/opam-repository.git,default
    fi
    opam install --switch=. --yes {{ oxcaml }} {{ dune }} {{ ocamlformat }} {{ qcheck_core }}

setup-wasm:
    opam install --switch=. --yes {{ oxcaml }} {{ dune }} {{ ocamlformat }} {{ wasm_of_ocaml }}

setup-demos:
    opam install --switch=. --jobs=2 --yes {{ oxcaml }} {{ dune }} 'ppx_expect.{{ jane_version }}' 'ppx_sexp_conv.{{ jane_version }}' 'capsule.{{ jane_version }}'

setup-sqlite:
    opam install --switch=. --jobs=2 --yes {{ oxcaml }} {{ dune }} {{ sqlite3 }}

setup-server:
    opam install --switch=. --jobs=2 --yes {{ oxcaml }} {{ dune }} {{ eio_main }} {{ cohttp_eio }}

setup-openapi:
    {{ redocly }} --version
    {{ schemathesis }} --version

setup-doc:
    opam pin add --switch=. --yes --no-action --kind=path oxcaml-odoc-patches.enabled ./tools/odoc-patches
    opam pin add --switch=. --yes --no-action odoc-parser.{{ odoc_version }} '{{ odoc_source }}'
    opam pin add --switch=. --yes --no-action odoc.{{ odoc_version }} '{{ odoc_source }}'
    opam install --switch=. --yes {{ oxcaml }} {{ dune }} {{ ocamlformat }} odoc.{{ odoc_version }}

setup-prove:
    nix build --max-jobs 2 --cores 2 --out-link {{ why3_toolchain }} '{{ why3_source }}'

build:
    opam exec --switch=. -- dune build

[positional-arguments]
run *args:
    opam exec --switch=. -- dune exec ./bin/main.exe -- "$@"

[positional-arguments]
demo *args:
    opam exec --switch=. -- dune exec ./examples/main.exe -- "$@"

demo-jane: prepare-build-dir
    opam exec --switch=. -- dune exec --profile demos --build-dir "$PWD/{{ demos_build }}" ./examples/jane/main.exe

test-demos: prepare-build-dir
    opam exec --switch=. -- dune runtest test/demos
    opam exec --switch=. -- dune runtest --profile demos --build-dir "$PWD/{{ demos_build }}" examples/jane

[positional-arguments]
demo-sqlite *args: prepare-build-dir
    opam exec --switch=. -- dune exec --profile sqlite --build-dir "$PWD/{{ sqlite_build }}" ./examples/sqlite/main.exe -- "$@"

test-sqlite: prepare-build-dir
    opam exec --switch=. -- dune runtest --profile sqlite --build-dir "$PWD/{{ sqlite_build }}" examples/sqlite

[private]
prepare-build-dir:
    @mkdir -p _build

wasm: prepare-build-dir
    opam exec --switch=. -- dune build --profile wasm --build-dir "$PWD/{{ wasm_build }}" ./examples/wasm/main.bc.wasm.js

[positional-arguments]
run-wasm *args: wasm
    node {{ wasm_build }}/default/examples/wasm/main.bc.wasm.js "$@"

[positional-arguments]
parallel *args:
    opam exec --switch=. -- dune exec ./examples/parallel/main.exe -- "$@"

bench-parallel: prepare-build-dir
    opam exec --switch=. -- dune build -j 2 --profile release --build-dir "$PWD/{{ parallel_build }}" ./examples/parallel/main.exe
    hyperfine --warmup 2 --runs 12 --metrics time_wall_clock:ms,time_cpu:ms \
        --export-json {{ parallel_build }}/benchmark.json \
        -n boxed-1 '{{ parallel_exe }} --size 2000000 --rounds 20 --domains 1 --boxed' \
        -n unboxed-1 '{{ parallel_exe }} --size 2000000 --rounds 20 --domains 1' \
        -n unboxed-2 '{{ parallel_exe }} --size 2000000 --rounds 20 --domains 2' \
        -n unboxed-4 '{{ parallel_exe }} --size 2000000 --rounds 20 --domains 4'

[positional-arguments]
serve *args: prepare-build-dir
    opam exec --switch=. -- dune exec --profile server --build-dir "$PWD/{{ server_build }}" ./examples/server/main.exe -- "$@"

build-server: prepare-build-dir
    opam exec --switch=. -- dune build --profile server --build-dir "$PWD/{{ server_build }}" ./examples/server/main.exe

test-server: build-server
    python3 test/server_test.py {{ server_build }}/default/examples/server/main.exe

lint-openapi:
    {{ redocly }} lint --extends spec {{ api_spec }}

doc-openapi:
    mkdir -p {{ api_build }}
    {{ redocly }} build-docs {{ api_spec }} --output {{ api_build }}/openapi.html

test-openapi: lint-openapi build-server
    python3 -B test/openapi_test.py {{ server_build }}/default/examples/server/main.exe {{ api_spec }} \
        {{ schemathesis }} run --phases examples,fuzzing --max-examples 32 --seed 42 \
        --checks not_a_server_error,status_code_conformance,content_type_conformance,response_schema_conformance,negative_data_rejection \
        --request-timeout 2 --max-failures 3

test:
    opam exec --switch=. -- dune runtest

[positional-arguments]
pbt *args:
    opam exec --switch=. -- dune exec ./test/order_properties.exe -- "$@"

mutation:
    opam exec --switch=. -- python3 tools/mutation_test.py

snapshot:
    opam exec --switch=. -- dune runtest test/snapshot

snapshot-accept:
    opam exec --switch=. -- dune promote test/snapshot/*.t

doc:
    opam exec --switch=. -- dune build @doc-private

[positional-arguments]
prove solver="z3":
    #!/bin/sh
    set -eu
    solver=$1
    case "$solver" in
        z3) prover=Z3 ;;
        alt-ergo) prover=Alt-Ergo ;;
        *) printf 'Choose z3 or alt-ergo. Received "%s".\n' "$solver" >&2; exit 1 ;;
    esac
    command -v "$solver" >/dev/null || { printf 'Install %s and add it to PATH.\n' "$solver" >&2; exit 1; }
    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT
    config="$work/why3.conf"
    touch "$config"
    {{ why3 }} --config "$config" config add-prover "$prover" "$solver" >/dev/null
    {{ why3 }} --config "$config" prove -P "$prover,," examples/proof/*.mlw

lint:
    opam exec --switch=. -- dune build --profile dev @all

fmt:
    opam exec --switch=. -- dune fmt

fmt-check:
    opam exec --switch=. -- dune build @fmt

check: lint test fmt-check
