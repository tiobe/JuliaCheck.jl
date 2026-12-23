module module_include_location

module MyBadStylePackage

    using Statistics

    include("SomeSubmodule.jl")
    import .SomeSubmodule

    include("CoreModule.jl")

    function foo()::Nothing
        return nothing
    end

    const MY_GLOB = 42

end # module MyBadStylePackage

const SOME_GLOBAL = 0.7

module AnotherBadStylePackage

    using Statistics

    """
    This function is documented, and should still be treated as something that prevents
    the const MY_GLOB to be considered 'at the top of the file'.
    """
    function foo()::Nothing
        return nothing
    end

    const MY_GLOB = 42

end # module MyBadStylePackage

module MyGoodStylePackage

    using Statistics

    include("SomeOtherSubModule.jl")  # includes should be placed below the import/using list
    import .SomeOtherSubModule

    include("SomeSubmodule.jl")  # except `include` for a submodule
    import .SomeSubmodule

    # a comment is no problem
    
    """
    and neither is a docstring right in front of a global
    """
    const YES_ANOTHER_ONE = 43

    const AND_ANOTHER = 44

    function foo()::Nothing
        return nothing
    end

end # module MyGoodStylePackage

module AnotherGoodStylePackage

    using Statistics

    # So, technically, this is another assignment, and as such should _not_ trigger
    # the rule on both this assignment and the assignment after it.
    string_assignment = """yes, this is a string assignment!"""

    const YET_ANOTHER_THINGIE = 5

end # module AnotherGoodStylePackage

# RM-39311: a type alias is not a variable. One that names a type that the file declares has to
# be written after it, so it is not reported. One of the types of Base could be at the top.
module TypeAliasStylePackage

    struct Point
        x::Int
    end

    abstract type AbstractShape end

    const Points = Vector{Point}  # Good: it names `Point`, declared above
    const Segment = Tuple{Point, Point}  # Good
    const MaybePoint = Union{Point, Nothing}  # Good
    const MaybeShape = Union{AbstractShape, Nothing} where T  # Good: names `AbstractShape`
    const Cloud = Points  # Good: an alias of an alias that is declared in the file
    global const GlobalPoints = Vector{Point}  # Good
    const global OtherGlobalPoints = Vector{Point}  # Good

    const Numbers = Vector{Int}  # Bad: only the types of Base, it can go to the top
    const MAX_POINTS = 10  # Bad: not a type alias
    const ORIGIN = Point(0)  # Bad: not a type alias, and so reported, as before
    const PointOrNothing = Point  # Good: the name of a type that the file declares

end # module TypeAliasStylePackage

# `global const` and `const global` are one declaration: it is reported once, and not once
# for each of its two nodes.
module GlobalKeywordStylePackage

    struct Marker end

    global const LIMIT = 20  # Bad: reported once
    const global OTHER_LIMIT = 30  # Bad: reported once

end # module GlobalKeywordStylePackage

# A misplaced global is reported once, however many statements come before it.
module ManyStatementsPackage

    function first_function()::Int
        return 1
    end

    function second_function()::Int
        return 2
    end

    function third_function()::Int
        return 3
    end

    const FIRST_LIMIT = 1  # Bad: reported once, and not once for each function
    const SECOND_LIMIT = 2  # Bad: reported once as well

end # module ManyStatementsPackage

end # module module_include_location

# A broadcast fills what the name already is, and creates no global.
filled .= 1.0
also_filled .+= 1.0
