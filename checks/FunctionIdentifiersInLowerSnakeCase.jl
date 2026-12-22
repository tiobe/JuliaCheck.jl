module FunctionIdentifiersInLowerSnakeCase

using ...Properties: inside, is_lower_snake, is_struct, get_func_name
using ...TypeAliasHelpers: BASE_TYPE_NAMES

include("_common.jl")

struct Check <: Analysis.Check end
Analysis.id(::Check) = "function-identifiers-in-lower-snake-case"
Analysis.severity(::Check) = 8
Analysis.synopsis(::Check) = "Function name should be written in \"lower_snake_case\""

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> kind(n) == K"function", node -> begin
        fname = get_func_name(node)
        if isnothing(fname) || (kind(fname.parent) == K".")
            return #RM-37316: do not trigger on extension of a function defined in another module
        end
        _check_function_name(this, ctxt, fname)
    end)
    return nothing
end

function _check_function_name(this::Check, ctxt::AnalysisContext, func_name::SyntaxNode)::Nothing
    if kind(func_name) != K"Identifier"
        # A method of an operator whose token is not an identifier, as in `(&)(a, b) = a` and
        # `function (:)(a, b) ... end`: operators have no case to check.
        return nothing
    end
    if inside(func_name, is_struct)
        # Inner constructors (functions inside a type definition) must match the
        # type's name, which must follow a different naming convention than
        # functions do, so they are excluded from this check.
        return nothing
    end
    fname = string(func_name)
    if _is_outer_constructor(ctxt, func_name)
        return nothing
    end
    if ! is_lower_snake(fname)
        report_violation(ctxt, this, func_name,
            "Function name $fname should be written in lower_snake_case."
            )
    end
    return nothing
end

"""
Whether the method named `func_name` is an outer constructor, which has the name of its
type: its name is a type of the file or one of `BASE_TYPE_NAMES`, or it has parameters, as
in `UnitRange{T}(r) where {T} = ...`, which only the constructor of a type can have. The
types that are declared in other files, and are not in that list, are not known.
"""
function _is_outer_constructor(ctxt::AnalysisContext, func_name::SyntaxNode)::Bool
    if kind(func_name.parent) == K"curly"
        return true
    end
    name = string(func_name)
    return name in BASE_TYPE_NAMES || name in known_types(ctxt)
end

end # module FunctionIdentifiersInLowerSnakeCase
