## Data and preprocessing
(meant to be a section in the corresponding paper)

We use the phased high-coverage 1000 Genomes Project call set (3,202 samples,
GRCh38; release 20220422) with sample pedigree and population annotations, the
GRCh38 strict accessibility mask (20160622), and the UCSC hg38 reference genome.
To polarise variants we additionally use the chimpanzee (panTro6) and rhesus
macaque (rheMac10) reference genomes together with the UCSC hg38-to-panTro6
and hg38-to-rheMac10 liftOver chain files.

For each autosome (chr1–22) we keep only biallelic single-nucleotide variants
and check every REF allele against the hg38 reference. We also record the
location of each run of unresolved bases (N) in the reference.

Next, we merge population, superpopulation and pedigree metadata and drop
every individual with a recorded parent, leaving only unrelated samples. For
each remaining individual we compare its two haplotypes and compute the
lengths of the intervals between consecutive heterozygous sites. Intervals
that span a gap in the reference are discarded.

Masking is based on the per-base labels of the strict accessibility mask:
only bases labelled as passing (P) are kept. All other bases are masked,
including those with too low or too high read depth or low mapping quality.
Heterozygous sites at masked positions are ignored. An interval's length is
the number of unmasked bases between its two end sites, so masked stretches do
not count toward its length.

### Polarisation

Polarisation is not needed for the main analysis and is therefore not applied
to the full panel. We only polarise the heterozygous SNVs of selected single
individuals to illustrate the effects of nearby mutations. To distinguish
ancestral from derived alleles we use two outgroups. Each site is mapped from hg38 to
the chimpanzee (panTro6) and rhesus macaque (rheMac10) assemblies with the
UCSC liftOver tool, and the outgroup base aligned to the site is read from
the respective reference (reverse-complemented if the alignment is on the
minus strand). Sites that cannot be lifted over have no outgroup base for
that species. The ancestral allele is then assigned as follows: if the
chimpanzee base is available and matches either REF or ALT, it determines
the ancestral allele; otherwise the macaque base is used in the same way. If
neither outgroup matches REF or ALT, or neither is available, the REF allele
is kept as ancestral. Whenever the ALT allele is inferred to be ancestral,
REF and ALT are swapped and the phased genotype is flipped accordingly (e.g.
0|1 becomes 1|0), so that in the polarised genotype 1 always denotes the
derived allele.

All processing is done in Julia (version 1.13) with a pinned package environment for
reproducibility. The preprocessing consists of downloading the data, parsing
the VCFs and computing the intervals, plus the optional polarisation of
individual samples. The
corresponding scripts are available at
[github](https://github.com/ArndtLab/IBSpector-human-data-preprocess).
