## Data and preprocessing

We use the phased high-coverage 1000 Genomes Project call set (3,202 samples,
GRCh38; release 20220422) with sample pedigree and population annotations, the
GRCh38 strict accessibility mask (20160622), and the UCSC hg38 reference genome.

For each autosome (chr1–22) we keep only biallelic single-nucleotide variants,
check every REF allele against the hg38 reference, and store the
derived-allele positions of each haplotype in an intermediate SQLite database.
We also record the location of each run of unresolved bases (N) in the
reference.

Next, we merge population, superpopulation and pedigree metadata and drop
every individual with a recorded parent, leaving only unrelated samples. For
each remaining individual we compare its two haplotypes and compute the
lengths of the intervals between consecutive heterozygous sites. Intervals
that span a gap in the reference are discarded.

We compute these IBS interval lengths under two masking schemes, both based on
the per-base labels of the strict accessibility mask. In the 'Pass' scheme,
only bases labelled as passing (P) are kept. All other bases are masked,
including those with too low or too high read depth or low mapping quality.
In the 'NotN' scheme, only bases labelled N (unresolved bases in the reference)
are masked, so almost the whole sequenced genome is kept. Under both schemes,
heterozygous sites at masked positions are ignored. An interval's length is
the number of unmasked bases between its two end sites, so masked stretches do
not count toward its length.

All processing is done in Julia (version 1.13) with a pinned package environment for
reproducibility. The preprocessing has three steps: downloading the data,
parsing the VCFs, and computing the intervals. The corresponding scripts are
available at [github](https://github.com/ArndtLab/IBSpector-human-data-preprocess).
