module DoNotChangeGeneratedIndices

using ...Properties: first_child, is_assignment, is_quoted_code, is_range

include("_common.jl")

struct Check<:Analysis.Check end
Analysis.id(::Check) = "do-not-change-generated-indices"
Analysis.severity(::Check) = 5

"The synopsis of the rule."
const SYNOPSIS = "Do not change generated indices"

"The functions that make the index of a loop: `for i in eachindex(xs)` and the like."
const INDEX_FUNCTIONS = ("eachindex", "enumerate", "axes")

"""
The nodes that hold code that is not run where it is written: functions, macros, anonymous
functions and `do` blocks, types and modules. An assignment in them is not an assignment to
the index of the loop. Quoted code is left out as well, see `is_quoted_code`.
"""
const SEPARATE_CODE = KSet"function -> macro do struct module"

"""
The nodes that have variables of their own: declarations of a variable and comprehensions.
An assignment in them is not an assignment to the index of the loop either.
"""
const OWN_VARIABLES = KSet"local global const comprehension typed_comprehension generator"

function Analysis.init(this::Check, ctxt::AnalysisContext)::Nothing
    register_syntaxnode_action(ctxt, n -> kind(n) == K"for",
        n -> _check_for_loop(this, ctxt, n))
    return nothing
end

"""
Report each assignment to a variable that a loop generates, in the body of the loop. A loop
can generate more than one variable: `for i in 1:3, j in eachindex(xs)`.
"""
function _check_for_loop(this::Check, ctxt::AnalysisContext, for_loop::SyntaxNode)::Nothing
    for (loop_var, iter_expr) in _iteration_specs(for_loop)
        if _generates_indices(iter_expr)
            # Look into the loop's body to see if `loop_var` is modified.
            body = numchildren(for_loop) == 2 ? children(for_loop)[2] : nothing
            @assert !isnothing(body) && kind(body) == K"block" "Empty loop: $for_loop"
            _frisk_for_modification(this, ctxt, body, _loop_var_to_string(loop_var))
        end
    end
    return nothing
end

"""
The variable and what it iterates over, for each `var in expr` of the loop: there is more
than one in `for i in 1:3, j in 1:3`.
"""
function _iteration_specs(for_loop::SyntaxNode)::Vector{Tuple{SyntaxNode, SyntaxNode}}
    if numchildren(for_loop) == 0 || kind(first_child(for_loop)) != K"iteration"
        return Tuple{SyntaxNode, SyntaxNode}[]
    end
    specs = filter(children(first_child(for_loop))) do spec
        return kind(spec) == K"in" && numchildren(spec) == 2
    end
    return [(children(spec)[1], children(spec)[2]) for spec in specs]
end

"Whether what the loop goes over makes an index: a range, `eachindex`, `enumerate`, `axes`."
function _generates_indices(iter_expr::SyntaxNode)::Bool
    if is_range(iter_expr)
        return true
    elseif kind(iter_expr) != K"call" || kind(first_child(iter_expr)) != K"Identifier"
        return false
    end

    return string(first_child(iter_expr)) in INDEX_FUNCTIONS
end

function _loop_var_to_string(var::SyntaxNode)::String
    x = var
    if kind(x) == K"tuple" x = first_child(x) end
    if kind(x) == K"Identifier" return string(x) end
    @debug "Can't find identifier in loop variable" var
    return ""
end

"""
Report the assignments to `var_name` in `node` and in what is in it, wherever they are:
in the branches of an `if` and of a `try`, in a condition, in the operand of `&&`, `||` and
`?:`, or in a macro call. The code that runs with other variables is left out, see
`_is_other_scope`.
"""
function _frisk_for_modification(this::Check, ctxt::AnalysisContext, node::SyntaxNode,
    var_name::String)::Nothing
    for target in _assigned_variables(node, var_name)
        report_violation(ctxt, this, target, SYNOPSIS)
    end

    if _is_other_scope(node, var_name)
        return nothing
    end

    for child in _searched_children(node, var_name)
        _frisk_for_modification(this, ctxt, child, var_name)
    end
    return nothing
end

"""
The nodes of the variable `var_name` that `node` gives a value to: the variable in
`i = 1`, `i += 1`, `i, j = j, i` and `(; i) = values`. Not the assignment to a part of it,
`i[1] = 1` and `i.x = 1`, nor the keyword of a call, `f(i = 1)`.
"""
function _assigned_variables(node::SyntaxNode, var_name::String)::Vector{SyntaxNode}
    if !(is_assignment(node) || kind(node) == K"op=")
        return SyntaxNode[]
    end

    return filter(target -> string(target) == var_name, _targets(first_child(node)))
end

"""
The variables that are given a value when `lhs` is the left side of an assignment, in
source order: the variable itself, the ones in a tuple, `a, b` and `(a, b)`, a named tuple,
`(; a, b)`, with its splats, `a, b...`, and types, `a::Int`.
"""
function _targets(lhs::SyntaxNode)::Vector{SyntaxNode}
    if kind(lhs) == K"Identifier"
        return [lhs]
    elseif kind(lhs) == K"::" && numchildren(lhs) > 0
        return _targets(first_child(lhs))
    elseif kind(lhs) in KSet"tuple parameters ..."
        return reduce(vcat, map(_targets, children(lhs)); init=SyntaxNode[])
    end
    return SyntaxNode[]
end

"""
Whether the code of `node` has `var_name` as a variable of its own, or runs apart from the
loop, so an assignment to `var_name` in it is not an assignment to the index:
- A function, a type, quoted code, a declaration and a comprehension, see `SEPARATE_CODE`
  and `OWN_VARIABLES`.
- A loop, a `let` and a `catch` that make a variable of that name. A loop that generates it
  is checked for it on its own, so it is not reported twice.
"""
function _is_other_scope(node::SyntaxNode, var_name::String)::Bool
    if kind(node) in SEPARATE_CODE || kind(node) in OWN_VARIABLES
        return true
    end

    return is_quoted_code(node) || _makes_variable(node, var_name)
end

"""
Whether the loop, the `let` or the `catch` `node` makes a variable called `var_name`, which
hides the one of the outer loop in its code: `for i in xs`, `let i = 1` and `catch i`.
"""
function _makes_variable(node::SyntaxNode, var_name::String)::Bool
    if kind(node) == K"for"
        return any(spec -> _has_name(spec[1], var_name), _iteration_specs(node))
    elseif kind(node) == K"let" && numchildren(node) > 0
        return any(declared -> _has_name(declared, var_name), children(first_child(node)))
    elseif kind(node) == K"catch" && numchildren(node) > 0
        return _has_name(first_child(node), var_name)
    end
    return false
end

"Whether `var_name` is the variable of `pattern`, or one of its variables: `(a, b)`."
function _has_name(pattern::SyntaxNode, var_name::String)::Bool
    if kind(pattern) == K"=" && numchildren(pattern) > 0
        pattern = first_child(pattern)
    end
    return any(target -> string(target) == var_name, _targets(pattern))
end

"""
The parts of `node` where an assignment to `var_name` is one to the index of the loop. In a
`let` it is the body, without the header that makes its variables. In a block, it is what
comes before a `local` declaration of the variable: the rest of the block is about the
variable of the declaration.
"""
function _searched_children(node::SyntaxNode, var_name::String)::Vector{SyntaxNode}
    if numchildren(node) == 0
        return SyntaxNode[]
    elseif kind(node) == K"let"
        return [children(node)[end]]
    elseif kind(node) == K"block"
        declared = findfirst(child -> _declares_local(child, var_name), children(node))
        return isnothing(declared) ? children(node) : children(node)[1:declared-1]
    end
    return children(node)
end

"Whether `node` is `local var_name`, `local var_name = 1` or `local a, var_name`."
function _declares_local(node::SyntaxNode, var_name::String)::Bool
    if kind(node) != K"local"
        return false
    end
    return any(child -> _has_name(child, var_name), children(node))
end

end # module DoNotChangeGeneratedIndices
