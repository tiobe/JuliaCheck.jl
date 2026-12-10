module FloatingPointHelpers

using JuliaSyntax: SyntaxNode, @K_str, @KSet_str, children, kind, numchildren
using ..Properties: get_func_arguments, infix_operator_name
using ..SyntaxNodeHelpers: ancestors

export is_float_expression, is_float_type

#=
Julia has no static types in the syntax tree, so whether an expression is a floating-point
number can only be guessed from the code. This module reports what the code shows: a literal,
a conversion, an arithmetic operation with such a value, or a variable that is declared or
assigned one in a scope that the expression can see. When nothing shows it, the answer is no.
=#

"The names of the floating-point types."
const FLOAT_TYPES = Set(["Float16", "Float32", "Float64", "BigFloat", "AbstractFloat"])

"The mathematical constants that are floating-point numbers."
const FLOAT_CONSTANTS = Set(["pi", "π", "ℯ"])

"""
The functions that return a floating-point number for a real number, also for an integer.
`float` and the constructors of the floating-point types do the same.
"""
const FLOAT_FUNCTIONS = Set([
    "float", "sqrt", "cbrt", "hypot", "exp", "exp2", "exp10", "expm1", "log", "log2", "log10",
    "log1p", "sin", "cos", "tan", "sec", "csc", "cot", "asin", "acos", "atan", "sinh", "cosh",
    "tanh", "asinh", "acosh", "atanh", "sind", "cosd", "tand", "deg2rad", "rad2deg",
])

"The functions that return a value of the type that is their first argument."
const FUNCTIONS_OF_A_TYPE = Set([
    "parse", "convert", "zero", "one", "eps", "typemax", "typemin", "rand", "randn",
])

"The infix operators that give a floating-point number if one of the operands is."
const ARITHMETIC_OPERATORS = Set(["+", "-", "*", "^", "÷", "%"])

"""
What the code says about the type of a variable where it is declared or assigned: the type
annotation, as in `x::Float64 = 1`, which decides on its own, and else the assigned value.
"""
struct Declaration
    annotation::Union{SyntaxNode, Nothing}
    value::Union{SyntaxNode, Nothing}
end

"""
The variables that are being followed, each as the scope and the name. A variable that is
assigned a value that depends on itself would be followed forever without it.
"""
const Followed = Set{Tuple{UInt, String}}

"""
The nodes that have a scope of their own for variables. The scope of a loop or a `let` is
taken to be part of the scope around it: the variable of a loop has the type of its
values anyway, and a program rarely uses the same name for different things in one function.
"""
_is_scope(node::SyntaxNode)::Bool = kind(node) ∈ KSet"function macro -> do module struct"

"""
Whether `node` is the name of a floating-point type, like `Float64` or `Base.Float64`.
"""
is_float_type(node::SyntaxNode)::Bool = _name(node) ∈ FLOAT_TYPES

"""
Whether `node` is an expression that is a floating-point number, as far as the code shows:

- a literal, like `0.1`, `1e-3` and `1.0f0`, or a constant like `pi`;
- a conversion or a function that returns a float, like `Float64(x)`, `float(x)` or `sqrt(x)`;
- an arithmetic operation with an operand that is one, like `x * 0.5`, or a division, which
  gives a float also for integers;
- a variable that is declared as a float, like `x::Float64`, or that is assigned an
  expression that is one, in a scope that `node` can see. For this the node must be part of a
  tree that has the declaration, as the ones that `parseall` gives.

An expression that is none of these is not reported, also if it is a float when running.
"""
is_float_expression(node::SyntaxNode)::Bool = _is_float(node, Followed())

function _is_float(node::SyntaxNode, followed::Followed)::Bool
    if kind(node) ∈ KSet"Float Float32"
        return true
    elseif kind(node) == K"Identifier"
        name = string(node)
        return name ∈ FLOAT_CONSTANTS || _is_float_variable(node, name, followed)
    elseif kind(node) == K"::"
        # A type assertion: `(x::Float64)`.
        return numchildren(node) == 2 && is_float_type(children(node)[2])
    elseif kind(node) ∈ KSet"call dotcall"
        return _is_float_call(node, followed)
    end
    return false
end

function _is_float_call(node::SyntaxNode, followed::Followed)::Bool
    operator = infix_operator_name(node)
    if !isnothing(operator)
        lhs, _, rhs = children(node)
        # The division of two integers is a float, and it is the one that is most often found.
        operator == "/" && return true
        return operator ∈ ARITHMETIC_OPERATORS &&
            (_is_float(lhs, followed) || _is_float(rhs, followed))
    end

    callee, arguments... = children(node)
    name = _name(callee)
    if isnothing(name)
        return false
    elseif name ∈ ("-", "+") && length(arguments) == 1
        return _is_float(only(arguments), followed)
    elseif name ∈ FLOAT_TYPES || name ∈ FLOAT_FUNCTIONS
        return true
    elseif name ∈ FUNCTIONS_OF_A_TYPE
        # `parse(Float64, text)` is a float, `rand()` is one and `rand(1:6)` is not.
        return isempty(arguments) ? name ∈ ("rand", "randn") : is_float_type(first(arguments))
    end
    return false
end

"""
The name of an identifier or of a qualified name like `Base.Float64`, or `nothing` for the rest.
"""
function _name(node::SyntaxNode)::Union{String, Nothing}
    if kind(node) == K"Identifier"
        return string(node)
    elseif kind(node) == K"." && numchildren(node) == 2
        return _name(last(children(node)))
    end
    return nothing
end

"""
The scopes where a variable that is used at `node` can be declared, from the inside out: the
functions around it, up to and including the module, or else the file.
"""
function _enclosing_scopes(node::SyntaxNode)::Vector{SyntaxNode}
    scopes = SyntaxNode[]
    for ancestor in ancestors(node)
        if _is_scope(ancestor) || isnothing(ancestor.parent)
            push!(scopes, ancestor)
            # The names of the module around a module are not known inside it.
            kind(ancestor) == K"module" && break
        end
    end
    return scopes
end

"""
Whether the variable `name`, used at `node`, is a float, as far as its innermost declaration
shows. If it is declared more than once there, one declaration that shows it is enough.
"""
function _is_float_variable(node::SyntaxNode, name::String, followed::Followed)::Bool
    for scope in _enclosing_scopes(node)
        key = (objectid(scope), name)
        key ∈ followed && return false
        declarations = _declarations(scope, name)
        isempty(declarations) && continue

        push!(followed, key)
        is_float = any(declaration -> _is_float_declaration(declaration, followed), declarations)
        delete!(followed, key)
        return is_float
    end
    return false
end

function _is_float_declaration(declaration::Declaration, followed::Followed)::Bool
    if !isnothing(declaration.annotation)
        return is_float_type(declaration.annotation)
    end
    return !isnothing(declaration.value) && _is_float(declaration.value, followed)
end

"""
The declarations of the variable `name` in `scope`: its parameters, if it has some, and the
assignments in it, but not the ones in the scopes inside it, which are other variables.
"""
function _declarations(scope::SyntaxNode, name::String)::Vector{Declaration}
    found = Declaration[]
    for parameter in _parameters(scope)
        append!(found, _parameter_declarations(parameter, name))
    end
    _collect_declarations!(found, scope, name)
    return found
end

function _parameters(scope::SyntaxNode)::Vector{SyntaxNode}
    if kind(scope) ∈ KSet"function macro"
        return get_func_arguments(scope)
    elseif kind(scope) ∈ KSet"-> do" && numchildren(scope) > 0
        # The parameters and then the body, in the lambda and in the block of a `do`.
        return [first(children(scope))]
    end
    return SyntaxNode[]
end

function _parameter_declarations(parameter::SyntaxNode, name::String)::Vector{Declaration}
    if kind(parameter) ∈ KSet"parameters tuple"
        return reduce(vcat, [_parameter_declarations(p, name) for p in children(parameter)];
                      init=Declaration[])
    elseif kind(parameter) == K"Identifier"
        return string(parameter) == name ? [Declaration(nothing, nothing)] : Declaration[]
    end
    declaration = _declaration_of_target(parameter, name)
    return isnothing(declaration) ? Declaration[] : [declaration]
end

function _collect_declarations!(found::Vector{Declaration}, node::SyntaxNode, name::String)::Nothing
    for child in something(children(node), SyntaxNode[])
        _is_scope(child) && continue
        declaration = _declaration_in(child, name)
        isnothing(declaration) || push!(found, declaration)
        _collect_declarations!(found, child, name)
    end
    return nothing
end

"The declaration of the variable `name` that is `node` itself, if it is one."
function _declaration_in(node::SyntaxNode, name::String)::Union{Declaration, Nothing}
    if kind(node) == K"=" && numchildren(node) == 2
        target, value = children(node)
        return _declaration_of_target(target, name, value)
    elseif kind(node) ∈ KSet"local global"
        # `local x::Float64`, without a value.
        for target in children(node)
            kind(target) == K"::" || continue
            declaration = _declaration_of_target(target, name)
            isnothing(declaration) || return declaration
        end
    end
    return nothing
end

"""
The declaration that `target` is, if it is the variable `name`, with `value` as its value: it
is either the name itself or the name with a type annotation, like `x::Float64`.
"""
function _declaration_of_target(target::SyntaxNode, name::String,
                                value::Union{SyntaxNode, Nothing}=nothing)::Union{Declaration, Nothing}
    if kind(target) == K"Identifier" && string(target) == name
        return Declaration(nothing, value)
    elseif kind(target) == K"::" && numchildren(target) == 2
        variable, annotation = children(target)
        if kind(variable) == K"Identifier" && string(variable) == name
            return Declaration(annotation, value)
        end
    elseif kind(target) == K"=" && numchildren(target) == 2
        # A parameter with a default value, like `x::Float64 = 0.5` or `tol = 1e-6`.
        return _declaration_of_target(children(target)[1], name, children(target)[2])
    end
    return nothing
end

end # module FloatingPointHelpers
