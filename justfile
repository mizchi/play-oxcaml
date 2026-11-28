oxcaml := "oxcaml-compiler.5.4.0-ox9"
dune := "dune.3.22.2+ox"

default:
    @just --list

setup:
    #!/bin/sh
    set -eu
    if [ ! -d _opam ]; then
        opam switch create . --yes --no-switch --packages={{ oxcaml }} \
            --repos=ox=git+https://github.com/oxcaml/opam-repository.git,default
    fi
    opam install --switch=. --yes {{ oxcaml }} {{ dune }}

build:
    opam exec --switch=. -- dune build

run:
    opam exec --switch=. -- dune exec ./main.exe
