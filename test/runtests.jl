using Test: @test #, @testset
using TestItems: @testitem
using TestItemRunner
using JuliaCheck

# The test items are in the other files of this folder: TestItemRunner finds them there.
@run_package_tests
