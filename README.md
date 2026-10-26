# IBSpector-human-data-preprocess

Preprocessing pipeline that downloads 1000 Genomes / UCSC reference data,
parses it into a SQLite database, and generates the individual panel used by
IBSpector. The pipeline is three Jupyter notebooks, run in order:

1. [download.ipynb](download.ipynb) — downloads all raw input data.
2. [parse.ipynb](parse.ipynb) — parses the raw VCFs/FASTAs into `IBSpector_human.db`.
3. [generate_panel.ipynb](generate_panel.ipynb) — builds the individual panel `*.arrow` files.

## Requirements

- Julia 1.12 (see `julia_version` in [Manifest.toml](Manifest.toml))
- `wget` on `PATH` (used by `download.ipynb`)

## Install / instantiate packages

This repo is a Julia project with a pinned `Manifest.toml`, and a local
package, [modules/ParseHelper.jl](modules/ParseHelper.jl), included as a path
dependency. From the repo root, install all packages (for both the main
project and the `ParseHelper` sub-package) with:

```sh
julia --project=. -e 'using Pkg; Pkg.instantiate()'
julia --project=modules/ParseHelper.jl -e 'using Pkg; Pkg.instantiate()'
```

This only needs to be run once (and again whenever `Project.toml` /
`Manifest.toml` change).

## Configuration

All three notebooks share a single [config.jl](config.jl), which defines:

- `rawdir` — where the raw downloaded data lives (input to `parse.ipynb` and
  `generate_panel.ipynb`, output of `download.ipynb`).
- `outdir` — where intermediates/output (`IBSpector_human.db`, `parse.log`,
  the panel `*.arrow` files) are written; defaults to the repo root.

Before running the pipeline, edit `config.jl` to point `rawdir` at wherever
you want the raw data stored on your machine:

```julia
const rawdir = "/scratch/local2/arndt/human-raw"
const outdir = @__DIR__
```

## Running the notebooks

Run the three notebooks in order (`download.ipynb`, `parse.ipynb`,
`generate_panel.ipynb`). `parse.ipynb` benefits from multiple threads
(`Threads.nthreads()` is used for parallel VCF parsing).

### With Jupyter / VS Code

- In VS Code, open a notebook and select a Julia kernel (requires the Julia
  and Jupyter extensions).
- Or install a Jupyter Julia kernel once via `using Pkg; Pkg.add("IJulia")`,
  then run `jupyter lab` / `jupyter notebook` and open the notebooks there.
- Set the thread count for the kernel via the `JULIA_NUM_THREADS`
  environment variable before launching VS Code / Jupyter.


### Without Jupyter: `run_notebook.sh`

To run a notebook without Jupyter/IJulia at all, use the included
[`run_notebook.sh`](run_notebook.sh) script:

```sh
./run_notebook.sh [-t THREADS] [-v] NOTEBOOK.ipynb
```

for example

```sh
./run_notebook.sh download.ipynb
./run_notebook.sh -t 32 -v parse.ipynb
./run_notebook.sh generate_panel.ipynb
```

The script extracts the code cells with `jq` and pipes them into
`julia --project`, so it only needs `julia` and `jq` (no Jupyter, IJulia
or `nbconvert`). As in Jupyter, the code runs in the notebook's own
directory, so `@__DIR__` and relative paths resolve the same way, and the
nearest project environment found from there upwards is used.

Options:

- `-t THREADS` sets the number of Julia threads (default: 64).
- `-v` echoes the source of each cell to stderr before it runs.
