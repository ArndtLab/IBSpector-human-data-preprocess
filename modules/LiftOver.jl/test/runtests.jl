using Test

using LiftOver



@testset "Genome" begin
	mktempdir() do tempdir
		genome_file = joinpath(tempdir, "test_genome.fa")
		open(genome_file, "w") do io
			write(io, ">chr1\nACGTACGTACGT\n")
			write(io, ">chr2\nTTTTCCCCAAAAGGGG\n")
		end
		run(`gzip -f $genome_file`, devnull, devnull, devnull)

		genome = LiftOver.Genome(genome_file.*".gz")
		@test genome.name == "test_genome.fa.gz"
		@test length(keys(genome.chrs)) == 2
		@test genome.chrs["chr1"] == "ACGTACGTACGT"
		@test genome.chrs["chr2"] == "TTTTCCCCAAAAGGGG"

		@test LiftOver.getbase(genome, "chr1", 1) == 'A'
		@test LiftOver.getbase(genome, "chr1", 5) == 'A'
		@test LiftOver.getbase(genome, "chr1", 5, '-') == 'T'
		@test LiftOver.getseq(genome, "chr1", 1, 3) == "ACG"
		@test LiftOver.getseq(genome, "chr1", 1, 3, '-') == "CGT"

	end

end


@testset "a" begin
	@test 1==1



	dir = "/scratch/local2/arndt/human-raw/hgdownload.soe.ucsc.edu/goldenPath"

	hg38 = LiftOver.Genome(joinpath(dir, "hg38/bigZips/hg38.fa.gz"))
	@test length(keys(hg38.chrs)) >= 24

	panTro6 = LiftOver.Genome(joinpath(dir, "panTro6/bigZips/panTro6.fa.gz"))




	chr = "chr1"
	pos = 10000000
	@test hg38.chrs[chr][pos:pos+10] == "cAggtggatca"

	@test LiftOver.getbase(hg38, chr, pos) == 'c'
	@test LiftOver.getbase(hg38, chr, pos+1) == 'A'
	@test LiftOver.getbase(hg38, nothing, 3) == '.'

	chain_file = joinpath(dir, "hg38/liftOver/hg38ToPanTro6.over.chain.gz")
	service = LiftOver.LiftOverService(chain_file)

	for i in 0:10
		posi = pos + i
		h = hg38.chrs[chr][posi:posi] 
		@test h[1] == LiftOver.getbase(hg38, chr, posi)
		@time pc,pp = LiftOver.liftover(service, chr, posi)	
		p = panTro6.chrs[pc][pp:pp]
		# @show "$chr:$posi ($h)-> $pc:$pp ($p)"
		@test uppercase(h) == uppercase(p)
	end


	L = 10
	chr_vec = [chr for i in 1:L]
	pos_vec = [pos + i for i in 1:L]

	for i in 1:L
		push!(chr_vec, "chr22")
		push!(pos_vec, 50804473 + i)
	end 

	push!(chr_vec, "chr22")
	push!(pos_vec, 50807818)

	@time r = LiftOver.liftover(service, chr_vec, pos_vec)
	for i in eachindex(chr_vec)
		h = hg38.chrs[chr_vec[i]][pos_vec[i]-1:pos_vec[i]+1]

		p = LiftOver.getseq(panTro6, r.chr[i], r.sstart[i], r.send[i])
		p *= " " * LiftOver.getseq(panTro6, r.chr[i], r.sstart[i], r.send[i], '-' )
		println("$(chr_vec[i]):$(pos_vec[i]) ($h) -> $(r.chr[i]):$(r.sstart[i])..$(r.send[i]) ($(r.strand[i])) ($p)")
		
		p = LiftOver.getseq(panTro6, r.chr[i], r.sstart[i], r.send[i], r.strand[i])
		@test uppercase(h) == uppercase(p)	|| isnothing(r.chr[i])
	end

end
