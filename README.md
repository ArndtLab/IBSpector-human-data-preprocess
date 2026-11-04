# IBSpector-human-data-preprocess

Preprocessing pipeline that downloads 1000 Genomes / UCSC reference data,
parses it into a SQLite database, and generates the individual panel used by
IBSpector. The pipeline is three Jupyter notebooks, run in order:

1. [download.ipynb](download.ipynb) — downloads all raw input data.
2. [parse.ipynb](parse.ipynb) — parses the raw VCFs/FASTAs into `IBSpector_human.db`.
3. [generate_panel.ipynb](generate_panel.ipynb) — builds the individual panel `*.arrow` files.

## Requirements

- Julia 1.13 (see `julia_version` in [Manifest.toml](Manifest.toml))
- `wget` on `PATH` (used by `download.ipynb`)
- UCSC `liftOver` on `PATH` (only for `ibs_spectrum_single_polarize.ipynb`)

## Install / instantiate packages

This repo is a Julia workspace with one pinned `Manifest.toml` at the root.
The local packages [modules/ParseHelper.jl](modules/ParseHelper.jl) and
[modules/LiftOver.jl](modules/LiftOver.jl) (and their `test/` environments)
are workspace members included as path dependencies, so they share the root
manifest and have no manifests of their own. From the repo root, install all
packages with:

```sh
julia --project=. -e 'using Pkg; Pkg.instantiate()'
```

The module tests run in their workspace test environments, e.g.

```sh
julia --project=modules/ParseHelper.jl/test modules/ParseHelper.jl/test/runtests.jl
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
const rawdir = "/tmp/human-raw"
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

## Further analyses

[ibs_spectrum_single_polarize.ipynb](ibs_spectrum_single_polarize.ipynb)
polarizes the heterozygous SNVs of a single sample (set `sample` in the
notebook; default `HG00097`). Polarization is not part of the main pipeline;
it is only run for individual samples to illustrate the effects of nearby
mutations.

For each autosome (chr1–22) the notebook reads the sample's genotypes from
the 1000 Genomes VCF, keeps biallelic SNVs, checks REF against hg38, and
drops homozygous sites. Each remaining site is lifted over to the chimpanzee
(panTro6) and rhesus macaque (rheMac10) assemblies with the local
[LiftOver](modules/LiftOver.jl) package, and the outgroup base at the site is
read from the corresponding reference. The ancestral allele is taken from
chimpanzee if its base matches REF or ALT, otherwise from macaque; if
neither matches (or neither site lifts over), REF is kept as ancestral. If
ALT is ancestral, the phased genotype is flipped (`0|1` ↔ `1|0`).

The result is written to `<sample>.pol.tsv` in `outdir`, with columns
`CHROM`, `POS`, `REF`, `ALT`, the 3-bp context in human, chimpanzee and
macaque (`Hs_seq`, `Pt_seq`, `Rm_seq`; `.` if not lifted over), the original
genotype `GT` and the polarized genotype `GT_polarized`.

Requirements: the data from `download.ipynb` (including the panTro6/rheMac10
references and the hg38 liftOver chains) and the UCSC `liftOver` binary on
`PATH`.
