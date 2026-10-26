#!/usr/bin/env bash
# Run the code cells of a Julia notebook non-interactively.
#
# Usage: run_notebook.sh [-t THREADS] [-v] NOTEBOOK.ipynb
#
# The code runs in the notebook's directory, as in Jupyter, with the
# nearest project environment found from there upwards (--proj).
# With -v, the source of each cell is echoed to stderr before it runs.
set -euo pipefail

threads=64
verbose=false
while getopts "t:v" opt; do
	case $opt in
		t) threads=$OPTARG ;;
		v) verbose=true ;;
		*) echo "usage: $0 [-t THREADS] [-v] NOTEBOOK.ipynb" >&2; exit 1 ;;
	esac
done
shift $((OPTIND - 1))

if [ $# -ne 1 ]; then
	echo "usage: $0 [-t THREADS] [-v] NOTEBOOK.ipynb" >&2
	exit 1
fi

# change to the dir of the notebook
cd "$(dirname "$1")"

# extract all code first, so a broken notebook does not start a partial run;
# cell source may be a list of lines or a single string;
# with -v, each cell is preceded by a statement printing its source to stderr
# (as a JSON string, which is a valid Julia string once $ is escaped);
# stdout is flushed first, so echo and output stay in order when piped
code=$(jq -r --argjson verbose "$verbose" '.cells[] | select(.cell_type=="code")
	| (.source | if type == "array" then join("") else . end) as $src
	| if $verbose and ($src | test("\\S")) then
		"flush(stdout); printstyled(stderr, \("── evaluating cell, output not shown ──\n" + $src + "\n" | @json | gsub("\\$"; "\\$")); color = :cyan)\n" + $src
	  else $src end' "$(basename "$1")")

# run julia 
julia -t "$threads" --proj - <<< "$code"
