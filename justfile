oxcaml := "oxcaml-compiler.5.4.0-ox9"
dune := "dune.3.22.2+ox"
ocamlformat := "ocamlformat.0.29.0+ox"

default:
    @just --list

setup:
    #!/bin/sh
    set -eu
    if [ ! -d _opam ]; then
        opam switch create . --yes --no-switch --packages={{ oxcaml }} \
            --repos=ox=git+https://github.com/oxcaml/opam-repository.git,default
    fi
    opam install --switch=. --yes {{ oxcaml }} {{ dune }} {{ ocamlformat }}

build:
    opam exec --switch=. -- dune build

run:
    opam exec --switch=. -- dune exec ./main.exe

test:
    opam exec --switch=. -- dune runtest

lint:
    opam exec --switch=. -- dune build --profile dev @all

fmt:
    opam exec --switch=. -- dune fmt

fmt-check:
    opam exec --switch=. -- dune build @fmt

check: lint test fmt-check
