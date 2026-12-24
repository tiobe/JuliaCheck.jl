module GlobalVariablesUpperSnakeCase

using ...Properties: is_fat_snake_case, is_assignment, is_field_assignment
using ...SymbolTable: node_is_declaration_of_global
using ...SyntaxNodeHelpers: get_all_assignees
using ...TypeAliasHelpers: is_plain_alias, is_type_alias

include("_common.jl")

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "global-variables-upper-snake-case"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Casing of globals"

"""
Whether `node` assigns a value to a variable. A type alias is a type, and not a variable
that holds a value: named unions are checked by `unions-upper-camel-case` instead, and no
rule checks the other aliases. A plain alias, `const A = B`, is another name for something
that can be anything.
"""
function _assigns_value(node::SyntaxNode, known::Set{String})::Bool
    if !is_assignment(node) || is_field_assignment(node)
        return false
    end

    return !is_type_alias(node, known) && !is_plain_alias(node)
end

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    known = known_types(ctxt)
    is_checked = n -> _assigns_value(n, known)
    register_syntaxnode_action(ctxt, is_checked, n -> begin
        ids = get_all_assignees(n)
        for id in ids
            if !node_is_declaration_of_global(ctxt.symboltable, id)
                continue
            end
            var_name::String = string(id)
            if !is_fat_snake_case(var_name)
                report_violation(ctxt, this, id,
                    "Variable '$var_name' should be written in UPPER_SNAKE_CASE")

            end
        end
    end)
    return nothing
end

end # module GlobalVariablesUpperSnakeCase
