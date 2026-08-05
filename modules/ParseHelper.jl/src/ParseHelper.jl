module ParseHelper

export PosAlt, pos, alt,
        Unmasked, Masked, ismasked, transform_pos, generate_mask, AbstractMask,
        # encodealt, decodealt,
        interval_lengths,
        unphased_interval_lengths,
        connect_to_db, 
        insert_M_into_db, query_M_from_db,
        insert_N_into_db, query_N_from_db,
        indvs_in_db

using Serialization
using SQLite, DataFrames


@inline function encodealt(state::Char)::Integer
    state == 'A' ? 0 :
    state == 'C' ? 1 :
    state == 'G' ? 2 :
    state == 'T' ? 3 :
    throw(ErrorException("Unknown state: $state"))
end

@inline function decodealt(s::Int32)::Char
    return s == 0 ? 'A' :
           s == 1 ? 'C' :
           s == 2 ? 'G' :
           s == 3 ? 'T' :
           throw(ErrorException("Unknown state: $s"))
end


struct PosAlt
    i::Int32
end

@inline function PosAlt(pos::Integer, alt::Char)
    s = encodealt(alt)
    return PosAlt((pos << 2) | s)
end

@inline pos(pa::PosAlt)::Int32 = pa.i >> 2
@inline alt(pa::PosAlt)::Char = decodealt(pa.i & Int32(3))

@inline Base.isless(pa1::PosAlt, pa2::PosAlt)::Bool = isless(pa1.i, pa2.i)
@inline Base.zero(::Type{PosAlt}) = PosAlt(0)
advance(pa::PosAlt)::PosAlt = PosAlt(pa.i + Int32(4))


# Masking function

abstract type AbstractMask end

struct Unmasked <: AbstractMask end

ismasked(m::Unmasked, p) = false
transform_pos(m::Unmasked, p) = p


struct Masked{T} <: AbstractMask
    maskv::Vector{Bool}
    cmaskv::Vector{T}
end

ismasked(m::Masked{T}, p) where T = m.maskv[p]
transform_pos(m::Masked{T}, p) where T = m.cmaskv[p]

generate_mask(v::Vector{Bool}) = 
    Masked{Int32}(v, accumulate(+, map(~, v), init = zero(Int32)))


# Interval Lenght function



function get_intervals(v1::Vector{T}, v2::Vector{T}, vn::Vector{T}) where T
    @assert issorted(v1)
    @assert issorted(v2)
    @assert issorted(vn)
    posv1 = Iterators.Stateful(v1)
    posv2 = Iterators.Stateful(v2)
    posn = Iterators.Stateful(vn)
    
    ils = Vector{Tuple{Int32, Int32}}()


    posmax::T = advance(max(length(v1) > 0 ? v1[end] : zero(T), length(v2) > 0 ? v2[end] : zero(T)))
    thispos::T = min(peek(posv1, posmax), peek(posv2, posmax))
    while peek(posn, posmax) < thispos; iterate(posn) end
    poslast = zero(T)

    # @show v1, v2, vn, pos, posmax, typeof(posmax)
    while thispos < posmax
        # @show pos, typeof(pos), peek(posv1, posmax), peek(posv2, posmax), peek(posn, posmax), ils
        if (peek(posv1, posmax) != peek(posv2, posmax)) &&
            ((peek(posv1, posmax) == thispos) || (peek(posv2, posmax) == thispos))
            if poslast != zero(T)
                p1 = pos(poslast)
                p2 = pos(thispos)
                len = p2 - p1
                # len could get 0 for double hits
                len > 0 && push!(ils, (p1, p2))
            end
            poslast = thispos
        end
        if peek(posn, posmax) == thispos
            poslast = zero(T)
        end
        while thispos == peek(posv1, posmax); iterate(posv1) end
        while thispos == peek(posv2, posmax); iterate(posv2) end
        while thispos == peek(posn, posmax); iterate(posn) end
        thispos = min(peek(posv1, posmax), peek(posv2, posmax), peek(posn, posmax))
    end
    return ils
end
    

function interval_lengths(db, 
        indv1::AbstractString, gt1::Integer, 
        indv2::AbstractString, gt2::Integer;
        masks = nothing)
    chrs = 1:22
    if isnothing(masks)
        masks = map(i -> Unmasked(), chrs)
    end
    ils = mapreduce(vcat, chrs, masks) do chr, mask
        chr = string(chr)
        v1 = filter(pa -> !ismasked(mask, pos(pa)), query_M_from_db(db, indv1, gt1, chr))
        v2 = filter(pa -> !ismasked(mask, pos(pa)), query_M_from_db(db, indv2, gt2, chr))
        intervals = get_intervals(
            v1,
            v2,
            query_N_from_db(db, chr)
        )
        map(t -> (transform_pos(mask, t[2]) - transform_pos(mask, t[1])), intervals)
    end
    return ils
end
    

function random_gt(va, vb)
    unique!(va)
    unique!(vb)
    ai = 1
    bi = 1
    v = similar(va, 0)
    while ai <= length(va) && bi <= length(vb)
        gta = ai <= length(va) ? va[ai] : typemax(eltype(va))
        gtb = bi <= length(vb) ? vb[bi] : typemax(eltype(vb))
        if gta == gtb
            push!(v, gta) # homozygous 
            ai += 1
            bi += 1
        elseif gta < gtb # heterozygous
            if rand(Bool)
                push!(v, gta)
            end
            ai += 1
        else             # heterozygous
            if rand(Bool)
                push!(v, gtb)
            end
            bi += 1
        end
    end
    return v
end


function unphased_interval_lengths(db, 
        indv1::AbstractString, 
        indv2::AbstractString;
        masks = nothing)
    chrs = 1:22
    if isnothing(masks)
        masks = map(i -> Unmasked(), chrs)
    end
    ils = mapreduce(vcat, chrs, masks) do chr, mask
        chr = string(chr)
        v1a = filter(pa -> !ismasked(mask, pos(pa)), query_M_from_db(db, indv1, 1, chr))
        v1b = filter(pa -> !ismasked(mask, pos(pa)), query_M_from_db(db, indv1, 2, chr))
        v2a = filter(pa -> !ismasked(mask, pos(pa)), query_M_from_db(db, indv2, 1, chr))
        v2b = filter(pa -> !ismasked(mask, pos(pa)), query_M_from_db(db, indv2, 2, chr))
        v1 = random_gt(v1a, v1b)
        v2 = random_gt(v2a, v2b)
        intervals = get_intervals(
            v1,
            v2,
            query_N_from_db(db, chr)
        )
        map(t -> (transform_pos(mask, t[2]) - transform_pos(mask, t[1])), intervals)
    end
    return ils
end

    
# Database functions
    
function connect_to_db(file::AbstractString, clear::Bool = false)
    if clear && isfile(file)
        rm(file)
    end
    needs_init = !isfile(file)

    db = SQLite.DB(file)
    SQLite.busy_timeout(db, 1000)
    if needs_init
        SQLite.execute(db, "CREATE TABLE MPosV (indv VARCHAR(8), gt INTEGER, chr VARCHAR(2), value BLOB);")
        SQLite.execute(db, "CREATE INDEX Midx ON MPosV(indv, gt, chr);")

        SQLite.execute(db, "CREATE TABLE NPosV (chr VARCHAR(2), value BLOB);")
        SQLite.execute(db, "CREATE INDEX Nidx ON NPosV(chr);")
    end

    return db
end

function insert_M_into_db(db::SQLite.DB, indv::AbstractString, gt::Integer, chr::AbstractString, value)
    io = IOBuffer()
    serialize(io, value)
    DBInterface.execute(db, "INSERT OR REPLACE INTO MPosV (indv, gt, chr, value) VALUES (?, ?, ?, ?);",
        (indv, gt, chr, take!(io)))
end

function insert_M_into_db(db::SQLite.DB,  indv::Vector, gt::Vector, chr::Vector, value)
    svalues = map(value) do v
        io = IOBuffer()
        serialize(io, v)
        take!(io)
    end
    # this is a lot faster

    DBInterface.executemany(db, "INSERT OR REPLACE INTO MPosV (indv, gt, chr, value) VALUES (?, ?, ?, ?);",
        (indv, gt, chr, svalues))
end

function query_M_from_db(db::SQLite.DB, indv::AbstractString, gt::Integer, chr::AbstractString)
    stmt = SQLite.Stmt(db, "SELECT value FROM MPosV WHERE indv = ? AND gt = ? AND chr = ?;")
    res = first(first(DBInterface.execute(stmt, (indv, gt, chr))))
    io = IOBuffer(res, read = true, write = false)
    return deserialize(io)
end

function insert_N_into_db(db::SQLite.DB, chr::AbstractString, value)
    io = IOBuffer()
    serialize(io, value)
    DBInterface.execute(db, "INSERT OR REPLACE INTO NPosV (chr, value) VALUES (?, ?);",
        (chr, take!(io)))
end

function query_N_from_db(db::SQLite.DB, chr::AbstractString)
    stmt = SQLite.Stmt(db, "SELECT value FROM NPosV WHERE chr = ?;")
    res = first(first(DBInterface.execute(stmt, (chr,))))
    io = IOBuffer(res, read = true, write = false)
    return deserialize(io)
end

function indvs_in_db(db)
    stmt = SQLite.Stmt(db, "SELECT indv FROM MPosV;")
    res = DBInterface.execute(stmt) |> DataFrame
    return(unique(res.indv))
end


end # module ParseHelper
