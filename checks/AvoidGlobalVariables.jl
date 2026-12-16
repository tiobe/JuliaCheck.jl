module AvoidGlobalVariables

using ...GlobalVariableHelpers: created_globals, global_assignees
using ...Properties: is_global_decl, is_constant, find_lhs_of_kind, NullableNode
using ...SymbolTable
using ...SyntaxNodeHelpers

include("_common.jl")

struct Check<:Analysis.Check
    already_reported::Set{SyntaxNode}
    Check() = new(Set{SyntaxNode}())
end
Analysis.id(::Check) = "avoid-global-variables"
Analysis.severity(::Check) = 3
Analysis.synopsis(::Check) = "Avoid global variables when possible"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_global_decl, node -> begin
        id = _first_identifier_to_report(node)
        if isnothing(id)
            return
        end
        if any(n -> kind(n) == K"const", ancestors(id))
            # Const global is OK
            return
        end
        if !is_global(ctxt.symboltable, id)
            return
        end
        if id ∈ this.already_reported
            return
        end
        push!(this.already_reported, id)

        report_violation(ctxt, this, id, synopsis(this))
        return nothing
    end)
    return nothing
end

"""
The identifier that a global declaration is reported on: the first one that it names, or the
first one that is not created by a function. A variable that a function creates is reported
by the rule `do-not-create-global-variables-in-functions`, and not by this one, so that each
global is reported by one of the two. In `global A, B = 1, 2`, with a global `A` at the
module level and no `B`, only `A` is left to this rule. Without an identifier, nothing is
reported.
"""
function _first_identifier_to_report(node::SyntaxNode)::NullableNode
    created = created_globals(node)
    if isempty(created)
        return find_lhs_of_kind(K"Identifier", node)
    end

    left = filter(name -> !any(other -> other === name, created), global_assignees(node))
    return isempty(left) ? nothing : first(left)
end

end # module AvoidGlobalVariables
