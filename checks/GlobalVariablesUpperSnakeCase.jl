module GlobalVariablesUpperSnakeCase

using ...Properties: is_fat_snake_case, is_assignment, is_field_assignment
using ...SymbolTable: is_global, node_is_declaration_of_variable
using ...SyntaxNodeHelpers: get_all_assignees
using ...TypeAliasHelpers: is_plain_alias, is_type_alias

include("_common.jl")

struct Check <: Analysis.Check end
Analysis.id(::Check) = "global-variables-upper-snake-case"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Casing of globals"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    # A type alias is a type, and not a variable that holds a value. Named unions are
    # checked by `unions-upper-camel-case` instead, and no rule checks the other aliases.
    # A plain alias, `const A = B`, is another name for something that can be anything.
    known = known_types(ctxt)
    is_checked = n -> is_assignment(n) && !is_field_assignment(n) &&
        !is_type_alias(n, known) && !is_plain_alias(n)
    register_syntaxnode_action(ctxt, is_checked, n -> begin
        ids = get_all_assignees(n)
        for id in ids
            if !is_global(ctxt.symboltable, id)
                continue
            end
            if !node_is_declaration_of_variable(ctxt.symboltable, id)
                continue
            end
            var_name::String = string(id)
            if !is_fat_snake_case(var_name)
                report_violation(ctxt, this, id, "Variable '$var_name' should be written in UPPER_SNAKE_CASE")

            end
        end
    end)
    return nothing
end

end # module GlobalVariablesUpperSnakeCase
