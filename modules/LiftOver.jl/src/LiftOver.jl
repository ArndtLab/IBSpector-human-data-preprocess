module LiftOver

using FASTX
using CodecZlib


struct Genome
    name::String
    filename::String
    chrs::Dict{String, String}

    function Genome(filename::String)
        if !isfile(filename)
            error("Genome file not found: $filename")
        end
        chrs = Dict{String, String}()


        reader = FASTAReader(GzipDecompressorStream(open(filename, "r")))
        record = FASTA.Record()
        while !eof(reader)
            read!(reader, record)
            chr = String(FASTA.identifier(record))
            seq = FASTA.sequence(String, record)
            chrs[chr] = seq
        end
        new(basename(filename), filename, chrs)
    end
end

function complement(base::Char)
    if base == 'A'
        return 'T'
    elseif base == 'T'
        return 'A'
    elseif base == 'C'
        return 'G'
    elseif base == 'G'
        return 'C'
    elseif base == 'a'
        return 't'
    elseif base == 't'
        return 'a'
    elseif base == 'c'
        return 'g'
    elseif base == 'g'
        return 'c'
    else
        return base
    end
end


function getbase(genome::Genome, chr, pos, strand = '+')
    if isnothing(chr) || isnothing(pos)
        return '.'
    end
    base = genome.chrs[chr][pos]
    if strand == '-'
        base = complement(base)
    end
    return base
end

function getseq(genome::Genome, chr, start, stop, strand = '+')
    if isnothing(chr) || isnothing(start) || isnothing(stop) || start < 1 || stop < 1 || start > stop    
        return "."
    end
    chrseq = genome.chrs[chr]
    seq = chrseq[start:stop]
    if strand == '-'
        seq = join(reverse(complement.(collect(seq))))
    end
    return seq
end

function getseq(genome::Genome, chr)
    return genome.chrs[chr]
end



struct LiftOverService
    chain_file::String

    function LiftOverService(chain_file::String)
        if !isfile(chain_file)
            error("Chain file not found: $chain_file")
        end
        new(chain_file)
    end
end


function liftover(service::LiftOverService, chr::AbstractString, pos::Int)
    mktempdir() do tempdir
        infile = joinpath(tempdir, "test.bed")
        bed = """
        $chr	$pos $pos	N
        """
        open(infile, "w") do io
            write(io, bed)
        end

        outfile = joinpath(tempdir, "lifted.bed")
        unlifted = joinpath(tempdir, "unlifted.bed")

        run(`liftOver $infile $(service.chain_file) $outfile $unlifted`, devnull, devnull, devnull)

        if isfile(outfile)
            lifted = read(outfile, String)
            s = split(lifted, '\t')
            return s[1], parse(Int, s[2])  # Return the lifted chromosome and position
        else
            return nothing
        end
    end
end


function liftover(service::LiftOverService, chr::AbstractVector, pos::AbstractVector)
    len = length(chr)
    if length(pos) != len
        error("Length of chromosome and position vectors must match")
    end

    mktempdir() do tempdir
        infile = joinpath(tempdir, "test.bed")
        open(infile, "w") do io
            for i in 1:len
                start = pos[i] - 1
                stop = pos[i] + 1 
                id = "$(chr[i]):$(pos[i])"
                score = 0
                strand = '+'
                write(io, "$(chr[i])\t$(start)\t$(stop)\t$id\t$score\t$strand\n")
            end
        end
        
        outfile = joinpath(tempdir, "lifted.bed")
        unlifted = joinpath(tempdir, "unlifted.bed")

        run(`liftOver $infile $(service.chain_file) $outfile $unlifted`, devnull, devnull, devnull)

        rchr = fill!(Vector{Union{String, Nothing}}(undef, len), nothing)
        rpos1 = fill!(Vector{Union{Int, Nothing}}(undef, len), nothing)
        rpos2 = fill!(Vector{Union{Int, Nothing}}(undef, len), nothing)
        rstrand = fill!(Vector{Union{Char, Nothing}}(undef, len), nothing)

    
        i = 1
        for line in eachline(outfile)
            sline = split(line, '\t')
            lchr = sline[1]
            lpos1 = parse(Int, sline[2])
            lpos2 = parse(Int, sline[3])
            lstrand = sline[6][1]
            if lstrand == '-'
                lpos1 += 1
                lpos2 += 1
            end
            while i <= len
                id = "$(chr[i]):$(pos[i])"
                if sline[4] == id
                    rchr[i] = lchr
                    rpos1[i] = lpos1
                    rpos2[i] = lpos2
                    rstrand[i] = lstrand
                    i += 1
                    break
                else
                    rchr[i] = nothing
                    rpos1[i] = nothing
                    rpos2[i] = nothing
                    rstrand[i] = nothing
                    i += 1
                end
            end
        end

        return (chr = rchr, sstart = rpos1, send = rpos2, strand = rstrand)   
    end
end





end # module LiftOver
