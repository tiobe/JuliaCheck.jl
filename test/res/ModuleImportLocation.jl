module module_import_location

module MyBadStylePackage

    import Statistics

    function foo()::Nothing
        return nothing
    end

    using Sys # Bad: other code appears before the import list

    include("SomeSubmodule.jl")
    import ..SomeSubmodule

end # module MyBadStylePackage

module MyGoodStylePackage

    using Statistics
    import Sys

    include("SomeSubmodule.jl")
    import ..SomeSubmodule

    function foo()::Nothing
        return nothing
    end

end # module MyGoodStylePackage

module MyLocalModules

    include("StylingPasses.jl")

    module Shell
    end

    "Documented."
    module Documented
    end

    function foo()::Nothing
        return nothing
    end

    include("passes/Late.jl")

    using .StylingPasses
    import .Shell
    using .Shell: run
    import .Shell as Sh
    using .Shell.Inner
    using .Documented, .Late

    using .Unknown # Bad: nothing here defines it
    using Shell # Bad: a package, not the module above
    using ..Shell # Bad: a module of the parent
    using Sys, .Shell # Bad: `Sys` can be at the top
    using .Below # Bad: `Below` is not defined yet

    include("Below.jl")
    include() # no file name

end # module MyLocalModules

end # module module_import_location
