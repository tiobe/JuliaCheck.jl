module module_single_export_line

module NotAlphabetical
    export
        add_milk,
        add_sugar,
        add_salt,
        add_eggs,
        add_butter     # Not in alphabetical order
end # module NotAlphabetical

module MultiplePerLine
    export add_butter, add_eggs, add_milk, add_salt, add_sugar
end # module MultiplePerLine

module MultiplePerLineInsideAList
    export
        add_butter,
        add_eggs, add_milk,
        add_salt,
        add_sugar, add_vanilla, add_yeast
end # module MultiplePerLineInsideAList

module OutOfOrderAndMultiplePerLine
    export add_salt, add_butter
end # module OutOfOrderAndMultiplePerLine

module OnlyTheFirstOutOfOrderIsReported
    export
        add_eggs,
        add_butter,
        add_milk,
        add_flour
end # module OnlyTheFirstOutOfOrderIsReported

module CaseIsIgnoredForTheOrder
    export
        add_Butter,
        add_eggs,
        Add_Milk,
        add_salt
end # module CaseIsIgnoredForTheOrder

module MacrosAndOperators
    export +, -, @add_butter, @add_eggs
end # module MacrosAndOperators

module MacrosOutOfOrder
    export
        @add_eggs,
        @add_butter
end # module MacrosOutOfOrder

module MacroAmongNames
    export
        add_butter,
        @add_eggs,
        add_milk
end # module MacroAmongNames

module MacroNamesIgnoreTheAtSign
    export
        add_butter,
        @add_milk,
        add_eggs
end # module MacroNamesIgnoreTheAtSign

module NonAsciiIdentifiers
    export café, naïve, école
end # module NonAsciiIdentifiers

module NonAsciiOutOfOrder
    # Names are compared by code point after case folding, so accents are not ignored:
    # an accented letter sorts after "z".
    export
        über,
        école
end # module NonAsciiOutOfOrder

module GoodStyleNonAscii
    export
        café,
        naïve,
        école,
        über
end # module GoodStyleNonAscii

module ExportFollowedByDefinitions
    export add_butter, add_eggs

    add_butter() = nothing
    add_eggs() = nothing
end # module ExportFollowedByDefinitions

module GoodStyleOneList
    export
        add_butter,
        add_eggs,
        add_milk,
        add_salt,
        add_sugar
end # module GoodStyleOneList

module GoodStyleOneStatementPerName
    export add_butter
    export add_eggs
    export add_milk
    export add_salt
    export add_sugar
end # module GoodStyleOneStatementPerName

module GoodStyleSingleName
    export add_butter
end # module GoodStyleSingleName

module GoodStyleNameOnTheKeywordLine
    export add_butter,
        add_eggs,
        add_milk
end # module GoodStyleNameOnTheKeywordLine

module GoodStyleCaseInsensitive
    export
        add_butter,
        Add_Eggs,
        add_milk
end # module GoodStyleCaseInsensitive

module GoodStyleSeparateStatementsAreSeparateLists
    # Each statement is a list of its own, so the order across statements is not checked.
    export add_milk
    export add_butter
end # module GoodStyleSeparateStatementsAreSeparateLists

module GoodStyleNoExports
    add_butter() = nothing
end # module GoodStyleNoExports

module Outer
    export
        outer_a,
        outer_b

    module Inner
        export inner_a, inner_b
    end # module Inner
end # module Outer

end # module_single_export_line
