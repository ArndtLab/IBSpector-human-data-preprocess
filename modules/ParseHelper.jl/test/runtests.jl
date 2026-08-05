using Test


using ParseHelper

@testset "PosAlt basics" begin
    pa = PosAlt(100, 'A')
    @test pos(pa) == 100
    @test alt(pa) == 'A'
    

    @test_throws InexactError PosAlt(2^31, 'A')
end


@testset "State encoding" begin
    @test ParseHelper.encodealt('A') == 0
    @test ParseHelper.encodealt('C') == 1
    @test ParseHelper.encodealt('G') == 2
    @test ParseHelper.encodealt('T') == 3
    @test_throws ErrorException ParseHelper.encodealt('N')

    @test ParseHelper.decodealt(Int32(0)) == 'A'
    @test ParseHelper.decodealt(Int32(1)) == 'C'
    @test ParseHelper.decodealt(Int32(2)) == 'G'
    @test ParseHelper.decodealt(Int32(3)) == 'T'
end


@testset "Masking" begin
    maskv = [false, false, true, false, true, true, false]
    m = generate_mask(maskv)

    @test ismasked(m, 1) == false
    @test ismasked(m, 2) == false
    @test ismasked(m, 3) == true
    @test ismasked(m, 4) == false
    @test ismasked(m, 5) == true
    @test ismasked(m, 6) == true
    @test ismasked(m, 7) == false

    @test transform_pos(m, 1) == 1
    @test transform_pos(m, 2) == 2
    @test transform_pos(m, 3) == 2
    @test transform_pos(m, 4) == 3
    @test transform_pos(m, 5) == 3
    @test transform_pos(m, 6) == 3
    @test transform_pos(m, 7) == 4
end


@testset "Interval Length" begin
    
    v1 = ((10,'A'),           (20,'C'), (30,'G'), (50,'T'))
    v2 = (          (15,'G'), (20,'A'), (30,'G'),          (90,'C'), (180,'T'))
    vn = ((12,'T'), (22,'T'),             (35,'T'), (45,'T'))

    v1 = [PosAlt(p,s) for (p,s) in v1]
    v2 = [PosAlt(p,s) for (p,s) in v2]
    vn = [PosAlt(p,s) for (p,s) in vn]    

    ils = ParseHelper.get_intervals(v1, v2, empty(vn))
    ils = map(x -> x[2] - x[1], ils)
    @test all(ils .== [5,5,30,40,90])

    ils = ParseHelper.get_intervals(v1, v2, vn)
    ils = map(x -> x[2] - x[1], ils)
    @test all(ils .== [5,40, 90])

    vn = ((12,'T'),            (50,'T'))
    vn = [PosAlt(p,s) for (p,s) in vn]    
    ils = ParseHelper.get_intervals(v1, v2, vn)
    ils = map(x -> x[2] - x[1], ils)
    @test all(ils .== [5, 30, 90])

    ils = ParseHelper.get_intervals(empty(v1), empty(v2), empty(vn))
    ils = map(x -> x[2] - x[1], ils)
    @test ils == Int32[]

end



@testset "unphased" begin
    v1 = collect(1:10)
    v2 = collect(5:15)
    v = ParseHelper.random_gt(v1, v1)
    @test v == v1
    v = ParseHelper.random_gt(v1, v2)
    @test length(v) >= 6


end



@testset "Database connection" begin
    dbfile = tempname()
    db = connect_to_db(dbfile, true)
    @test isfile(dbfile)


    v = [1,2,3,4,4645,5,6,7,8,9]
    indv = "indv1"

    insert_M_into_db(db, indv, 1, "1", v)
    res = query_M_from_db(db, indv, 1, "1")
    @test res == v

    ivals = ["indv1","indv2","indv3"]
    cvals = ["1", "17", "18"]
    gvals = [1,1,2]
    vvals = [[10,20,30], [40,50,60], [70,80,90]]

    insert_M_into_db(db, ivals, gvals, cvals, vvals)
    res1 = query_M_from_db(db, "indv2", 1, "17")
    @test res1 == [40,50,60]
    res2 = query_M_from_db(db, "indv3", 2, "18")
    @test res2 == [70,80,90]

    nvals = [10,20,30,40,50]
    insert_N_into_db(db, "1", nvals)
    nres = query_N_from_db(db, "1")
    @test nres == nvals



    rm(dbfile)
end