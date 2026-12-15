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
    export café, école, naïve
end # module NonAsciiIdentifiers

module NonAsciiOutOfOrder
    export
        naïve,
        école
end # module NonAsciiOutOfOrder

module GoodStyleNonAscii
    # Case and accents are ignored: école is ordered as ecole.
    export
        café,
        École,
        foo,
        naïve,
        über
end # module GoodStyleNonAscii

module InterpolationHasNoNameToOrder
    # The name of an interpolation is only known when the code runs: it is not ordered, but
    # it still takes a line of its own.
    export
        add_butter,
        $name,
        add_eggs
end # module InterpolationHasNoNameToOrder

module InterpolationOnTheLineOfAnotherName
    export add_butter, $name
end # module InterpolationOnTheLineOfAnotherName

module InterpolationDoesNotHideAnOrderViolation
    export
        add_eggs,
        $name,
        add_butter
end # module InterpolationDoesNotHideAnOrderViolation

module VarNamesAreOrderedByTheirName
    export
        var"add butter",
        add_eggs
end # module VarNamesAreOrderedByTheirName

module VarNamesOutOfOrder
    export
        var"zed",
        add_eggs
end # module VarNamesOutOfOrder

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

module OutOfOrderAcrossStatements
    export add_milk
    export add_butter
end # module OutOfOrderAcrossStatements

module OutOfOrderBetweenAListAndAStatement
    export
        add_butter,
        add_milk
    export add_eggs
end # module OutOfOrderBetweenAListAndAStatement

module OnlyTheFirstOutOfOrderAcrossStatementsIsReported
    export add_eggs
    export add_butter
    export add_flour
    export add_ant
end # module OnlyTheFirstOutOfOrderAcrossStatementsIsReported

module GoodStyleAcrossStatements
    export add_butter
    export
        add_eggs,
        add_milk
    export add_salt
end # module GoodStyleAcrossStatements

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

module NestedModulesHaveTheirOwnList
    export zebra

    module Inner
        export alpha
    end # module Inner

    export zulu
end # module NestedModulesHaveTheirOwnList

module StatementsSharingALine
    export add_butter; export add_eggs
end # module StatementsSharingALine

module EmptyModule
end # module EmptyModule

end # module_single_export_line
