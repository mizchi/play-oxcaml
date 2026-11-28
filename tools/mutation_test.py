import shutil
import subprocess
import tempfile
from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class Mutation:
    name: str
    original: str
    replacement: str


MUTATIONS = (
    Mutation("accept zero quantity", "quantity <= 0L", "quantity < 0L"),
    Mutation(
        "accept a negative unit price",
        "unit_price_cents < 0L",
        "unit_price_cents < (-1L)",
    ),
    Mutation("reject zero unit price", "unit_price_cents < 0L", "unit_price_cents <= 0L"),
    Mutation(
        "add quantity and price",
        "Int64.mul quantity unit_price_cents",
        "Int64.add quantity unit_price_cents",
    ),
    Mutation("discard previous subtotals", "Int64.add total_cents subtotal", "subtotal"),
    Mutation("reverse line totals", "List.rev subtotals", "subtotals"),
    Mutation(
        "ignore running total when checking overflow",
        "Int64.sub Int64.max_int total_cents",
        "Int64.max_int",
    ),
    Mutation(
        "reject the exact upper bound",
        "unit_price_cents > Int64.div",
        "unit_price_cents >= Int64.div",
    ),
)


def run_properties(workspace):
    target = "test/order_properties.exe"
    subprocess.run(
        ["dune", "build", "-j", "2", target],
        cwd=workspace,
        check=True,
        timeout=60,
    )
    return subprocess.run(
        [workspace / "_build" / "default" / target, "--seed", "42", "--no-colors"],
        cwd=workspace,
        text=True,
        capture_output=True,
        timeout=10,
    )


def main():
    with tempfile.TemporaryDirectory(prefix="play-oxcaml-mutation-") as scratch:
        workspace = Path(scratch)
        for directory in ("lib/domain", "lib/workflow"):
            shutil.copytree(directory, workspace / directory)
        (workspace / "test").mkdir()
        for file in ("dune-project", "test/dune", "test/order_properties.ml"):
            shutil.copyfile(file, workspace / file)

        path = workspace / "lib/domain/order.ml"
        source = path.read_text()
        baseline = run_properties(workspace)
        if baseline.returncode != 0:
            raise SystemExit(f"Unmodified tests failed:\n{baseline.stdout}{baseline.stderr}")

        survived = 0
        for mutation in MUTATIONS:
            if source.count(mutation.original) != 1:
                raise SystemExit(f"Expected one source match for {mutation.name!r}")
            path.write_text(source.replace(mutation.original, mutation.replacement, 1))
            result = run_properties(workspace)
            if result.returncode == 0:
                survived += 1
                print(f"SURVIVED  {mutation.name}", flush=True)
            elif result.returncode == 1 and "failure (" in result.stdout:
                print(f"KILLED    {mutation.name}", flush=True)
            else:
                raise SystemExit(
                    f"Test runner error for {mutation.name!r}:\n{result.stdout}{result.stderr}"
                )

        print(f"{len(MUTATIONS) - survived}/{len(MUTATIONS)} mutations killed")
        return int(survived > 0)


if __name__ == "__main__":
    raise SystemExit(main())
