module AvoidContainersWithAbstractTypes

using JuliaSyntax: is_leaf
using ...Properties: is_assignment

include("_common.jl")

#=
The intent of this rule is to work with the Julia optimization:
https://docs.julialang.org/en/v1/manual/arrays/
https://docs.julialang.org/en/v1/manual/performance-tips/#man-performance-abstract-container

> In general, unlike many other technical computing languages, Julia does not expect
> programs to be written in a vectorized style for performance. Julia's compiler uses type
> inference and generates optimized code for scalar array indexing, allowing programs to be
> written in a style that is convenient and readable, without sacrificing performance, and
> using less memory at times.

And if any abstract number type is used, then I presume that Julia cannot do this.

Unfortunately, it does not seem to be possible to do this programmatically. JuliaSyntax has
no in-depth knowledge of the Julia type system, and to check it as types in Julia itself
seems to require eval hackery, which is potentially risky.
=#

"""
Set of all the abstract number types that can be flagged for usage in a container.

The documentation page https://docs.julialang.org/en/v1/base/numbers/ was used for this set.
"""
const ABSTRACT_NUMBER_TYPES = Set([
    "Number",
    "Real",
    "AbstractFloat",
    "Integer",
    "Signed",
    "Unsigned",
    "AbstractIrrational",
])

"""
Names of the types that only say which values are accepted, and hold no elements of their
own: a `Union` is one of its types, and a tuple or a named tuple is covariant, so a
`Tuple{Integer, Integer}` holds two values of any concrete integer type. As the whole
right-hand side of an assignment they are an alias to use in signatures, as in
`const DimOrInd = Union{Integer, Colon}`, and not a container. Inside another container they
still count: `Vector{Union{Real, Nothing}}` stores values of an abstract type.
"""
const TYPE_BOUNDS = Set(["Union", "Tuple", "NTuple", "NamedTuple"])

struct Check <: Analysis.AbstractCheck end
Analysis.id(::Check) = "avoid-containers-with-abstract-types"
Analysis.severity(::Check) = 6
Analysis.synopsis(::Check) = "Avoid containers with abstract types"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, _is_container, n -> _check(this, ctxt, n))
    return nothing
end

#=
Structure of a typical node we want to check here:
(= num_vector (ref Real 1.0 2 3))
We want to check the type right-hand side of the assignment.
For some invocations, this is also wrapped inside a call (eg. list comprehensions)
=#
function _is_container(node::SyntaxNode)::Bool
    if !is_assignment(node) || numchildren(node) < 2
        return false
    end
    rhs = children(node)[2]
    return !is_leaf(rhs) && kind(rhs) in KSet"ref call curly"
end

function _check(this::Check, ctxt::AnalysisContext, node::SyntaxNode)::Nothing
    assignment_rhs = children(node)[2]
    for id_type_node in _get_identifier_nodes_to_check(assignment_rhs)
        type_to_check = String(id_type_node.val)
        if type_to_check in ABSTRACT_NUMBER_TYPES
            report_violation(
                ctxt,
                this,
                id_type_node,
                "Type '$type_to_check' is an abstract number type and should not be used " *
                "as a container type.",
            )
        end
    end
    return nothing
end

#=
Curly braces notations get translated like this:
- Array{Number}[] => (ref (curly Array Number))
- Array{Array}{Number}[] => (curly Array (curly Array Number))
- Dict{String, Real}() => (call (curly Dict String Real))
- Tuple{} => (curly Tuple), with no parameters at all
As such, to find the types of multidimensional arrays and of containers with more than
one type parameter, it's convenient to be able to walk down the tree and collect every
identifier that is a type parameter.
=#
function _get_identifier_nodes_to_check(node::SyntaxNode)::Vector{SyntaxNode}
    found = SyntaxNode[]
    if !_is_type_bound(node)
        _collect_identifier_nodes!(found, node)
    end
    return found
end

# Whether the container in `node` is a `Union` or a (named) tuple, see `TYPE_BOUNDS`.
function _is_type_bound(node::SyntaxNode)::Bool
    while kind(node) in KSet"ref call"
        node = children(node)[1]
    end

    if kind(node) != K"curly"
        return false
    end
    name = children(node)[1]
    return kind(name) == K"Identifier" && String(name.val) in TYPE_BOUNDS
end

function _collect_identifier_nodes!(found::Vector{SyntaxNode}, node::SyntaxNode)::Nothing
    if kind(node) == K"Identifier"
        push!(found, node)
    elseif kind(node) == K"ref"
        _collect_identifier_nodes!(found, children(node)[1])
    elseif kind(node) == K"call"
        # `Integer(x)` calls the type like a function: it converts a value and creates no
        # container. Only a call of a type with parameters, as in `Set{Integer}()`, has any.
        callee = children(node)[1]
        if kind(callee) != K"Identifier"
            _collect_identifier_nodes!(found, callee)
        end
    elseif kind(node) == K"curly"
        # The first child is the name of the container: only the parameters are types.
        for parameter in children(node)[2:end]
            _collect_identifier_nodes!(found, parameter)
        end
    end
    return nothing
end

end # end AvoidContainersWithAbstractTypes
