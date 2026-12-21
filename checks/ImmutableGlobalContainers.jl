module ImmutableGlobalContainers

using ...ContainerHelpers: container_with_contents
using ...GlobalVariableHelpers: assigned_identifiers, constant_assignments,
    is_global_constant

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "immutable-global-containers"
Analysis.severity(::Check) = 8

"The synopsis of the rule."
const SYNOPSIS = "Global container variables should be immutable"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, is_global_constant, n -> _check(this, ctxt, n))
    return nothing
end

"""
Report the constant that a `const` statement gives a container that can be changed, on its
name. The statement of a list of constants, `const A, B = [1], [2]`, is left alone, as it is
not known which value goes with which name when a value is not written out.
"""
function _check(this::Check, ctxt::AnalysisContext, const_node::SyntaxNode)::Nothing
    for assignment in constant_assignments(const_node)
        left_side, value = children(assignment)
        names = assigned_identifiers(left_side)
        container = container_with_contents(value)
        if length(names) == 1 && kind(left_side) != K"tuple" && !isnothing(container)
            name = only(names)
            noun = _noun(container)
            example = _example(container)
            report_violation(
                ctxt, this, name,
                "Global container '$name' is a mutable $noun; " *
                "use an immutable container, such as $example."
            )
        end
    end
    return nothing
end

"The word for the kind of container that `container_with_contents` gives."
function _noun(container::Symbol)::String
    return container == :dictionary ? "dictionary" : string(container)
end

"""
An immutable container to use instead. A tuple does it for an array, and for a set that is
only searched with `in`, but it is not a lookup by key like a dictionary is.
"""
function _example(container::Symbol)::String
    if container == :dictionary
        return "a NamedTuple or a Base.ImmutableDict"
    end
    return "a tuple"
end

end # module ImmutableGlobalContainers
