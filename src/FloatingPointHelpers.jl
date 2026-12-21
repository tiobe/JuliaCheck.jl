module FloatingPointHelpers

using JuliaSyntax: SyntaxNode, @K_str, @KSet_str, children, is_infix_op_call, kind
using JuliaSyntax: numchildren
using ..Properties: get_func_arguments, is_broadcasting
using ..SyntaxNodeHelpers: ancestors

export infix_call, is_float_expression, is_float_type, qualified_name

#=
Julia has no static types in the syntax tree, so whether an expression is a floating-point
number can only be guessed from the code. This module reports what the code shows: a literal,
a conversion, an arithmetic operation with such a value, or a variable that is declared,
assigned or updated with one in a scope that the expression can see. When nothing shows it,
the answer is no.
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
    "parse", "convert", "zero", "one", "eps", "typemax", "typemin",
])

"""
The functions that return a random number, or an array of them: `rand()` and `rand(Float64)`
are a number, while `rand(Float64, 3)` is an array.
"""
const RANDOM_FUNCTIONS = Set(["rand", "randn"])

"The infix operators that give a floating-point number if one of the operands is."
const ARITHMETIC_OPERATORS = Set(["+", "-", "*", "^", "÷", "%"])

"""
What the code says about the type of a variable where it is declared or assigned: the type
annotation, as in `x::Float64 = 1`, which decides on its own, and else the assigned value.

An update, like `x += 0.5`, is not a declaration of its own: it changes a variable that is
declared somewhere else, if not in the same scope then in the one around. The value of an
update is the assignment itself.
"""
struct Declaration
    annotation::Union{SyntaxNode, Nothing}
    value::Union{SyntaxNode, Nothing}
    update::Bool

    Declaration(annotation, value, update=false) = new(annotation, value, update)
end

"""
The variables that are being followed, each as the scope and the name. A variable that is
assigned a value that depends on itself would be followed forever without it.
"""
const Followed = Set{Tuple{UInt, String}}

"The children of an update like `x += 1`: the variable, the operator and the value."
const UPDATE_CHILDREN = 3

"The fewest children of an infix call like `a + b`: the first operand, the operator and the rest."
const INFIX_CALL_CHILDREN = 3

"""
The nodes that have a scope of their own for variables. The scope of a loop or a `let` is
taken to be part of the scope around it: the variable of a loop has the type of its
values anyway, and a program rarely uses the same name for different things in one function.
"""
_is_scope(node::SyntaxNode)::Bool = kind(node) ∈ KSet"function macro -> do module struct"

"""
Whether `node` is the name of a floating-point type, like `Float64` or `Base.Float64`.
"""
is_float_type(node::SyntaxNode)::Bool = qualified_name(node) ∈ FLOAT_TYPES

"""
Whether `node` is an expression that is a floating-point number, as far as the code shows:

- a literal, like `0.1`, `1e-3` and `1.0f0`, or a constant like `pi` or `Base.pi`;
- a conversion or a function that returns a float, like `Float64(x)`, `float(x)` or `sqrt(x)`;
- an arithmetic operation with an operand that is one, like `x * 0.5`, or a division, which
  gives a float also for integers;
- a variable that is declared as a float, like `x::Float64`, or that is assigned an
  expression that is one, also by destructuring, like `a, b = 0.5, 1`, or updated with one,
  like `x += 0.5` or `x /= 2`, in a scope that `node` can see. For this the node must be part
  of a tree that has the declaration, as the ones that `parseall` gives;
- an update, like `x += 0.5`, which has the value of the operation, in the same way.

An expression that is none of these is not reported, also if it is a float when running.
"""
is_float_expression(node::SyntaxNode)::Bool = _is_float(node, Followed())

function _is_float(node::SyntaxNode, followed::Followed)::Bool
    if kind(node) ∈ KSet"Float Float32"
        return true
    elseif kind(node) == K"Identifier"
        name = string(node)
        return name ∈ FLOAT_CONSTANTS || _is_float_variable(node, name, followed)
    elseif kind(node) == K"."
        # A qualified constant, like `Base.pi`.
        return qualified_name(node) ∈ FLOAT_CONSTANTS
    elseif kind(node) == K"::"
        # A type assertion: `(x::Float64)`.
        return numchildren(node) == 2 && is_float_type(children(node)[2])
    elseif kind(node) ∈ KSet"call dotcall"
        return _is_float_call(node, followed)
    elseif kind(node) == K"op="
        return _is_float_update(node, followed)
    end
    return false
end

"""
Whether the update `x op= value` is a float. It is the value of `x op value`, so it is one for
a division, and for the other arithmetic operators if one of the two is. The update of an array
by broadcasting, like `x .+= 0.5` and `@. x += 0.5`, is not one: it is for arrays.
"""
function _is_float_update(node::SyntaxNode, followed::Followed)::Bool
    if numchildren(node) != UPDATE_CHILDREN || is_broadcasting(node)
        return false
    end
    target, operator, value = children(node)
    operator_name = string(operator)
    operator_name == "/" && return true
    return operator_name ∈ ARITHMETIC_OPERATORS &&
        (_is_float(target, followed) || _is_float(value, followed))
end

"""
The operator, as its name, and the operands of the infix operator call `node`, like `a + b` or
`a .+ b`, or `nothing` for any other node, also for a call like `f(a, b)`.

A chain of `+`, `*` or `++`, like `a + b + 0.5`, is one call with all the operands, and the
operator is in the children only once, after the first operand: `a`, `+`, `b` and `0.5`.
The chains of the other operators, like `a - b - c`, are calls inside calls.
"""
function infix_call(node::SyntaxNode)::Union{Tuple{String, Vector{SyntaxNode}}, Nothing}
    is_call = kind(node) ∈ KSet"call dotcall" && is_infix_op_call(node)
    if !is_call || numchildren(node) < INFIX_CALL_CHILDREN
        return nothing
    end
    first_operand, operator, other_operands... = children(node)
    return string(operator), [first_operand; other_operands]
end

function _is_float_call(node::SyntaxNode, followed::Followed)::Bool
    infix = infix_call(node)
    if !isnothing(infix)
        operator, operands = infix
        # The division of two integers is a float, and it is the one that is most often found.
        operator == "/" && return true
        return operator ∈ ARITHMETIC_OPERATORS &&
            any(operand -> _is_float(operand, followed), operands)
    end

    callee, arguments... = children(node)
    name = qualified_name(callee)
    if isnothing(name)
        return false
    elseif name ∈ ("-", "+") && length(arguments) == 1
        return _is_float(only(arguments), followed)
    elseif name ∈ FLOAT_TYPES || name ∈ FLOAT_FUNCTIONS
        return true
    elseif name ∈ RANDOM_FUNCTIONS
        return _is_random_float(arguments)
    elseif name ∈ FUNCTIONS_OF_A_TYPE
        # `parse(Float64, text)` is a float, and `parse(Int, text)` is not.
        return !isempty(arguments) && is_float_type(first(arguments))
    end
    return false
end

"""
Whether a call of `rand` or `randn` with these arguments gives one float: `rand()`,
`rand(Float64)` and `rand(rng, Float64)`. `rand(1:6)` is not one, and `rand(Float64, 3)` is an
array.
"""
function _is_random_float(arguments::AbstractVector{SyntaxNode})::Bool
    isempty(arguments) && return true
    return length(arguments) <= 2 && is_float_type(last(arguments))
end

"""
The name of an identifier or of a qualified name like `Base.Float64`, or `nothing` for the rest.
"""
function qualified_name(node::SyntaxNode)::Union{String, Nothing}
    if kind(node) == K"Identifier"
        return string(node)
    elseif kind(node) == K"." && numchildren(node) == 2
        return qualified_name(last(children(node)))
    end
    return nothing
end

"""
The scopes where a variable that is used at `node` can be declared, from the inside out: the
functions around it, up to and including the module, or else the file.
"""
function _enclosing_scopes(node::SyntaxNode)::Vector{SyntaxNode}
    is_scope_or_file(ancestor) = _is_scope(ancestor) || isnothing(ancestor.parent)
    scopes = filter(is_scope_or_file, ancestors(node))
    # The names of the module around a module are not known inside it.
    innermost_module = findfirst(scope -> kind(scope) == K"module", scopes)
    return isnothing(innermost_module) ? scopes : scopes[1:innermost_module]
end

"""
Whether the variable `name`, used at `node`, is a float, as far as its innermost declaration
shows. If it is declared more than once there, one declaration that shows it is enough.

The updates, like `x += 1`, are not declarations: a scope that has only those does not hide the
variable of the scope around it, and they count as declarations of that variable. If there is
no other, they are all there is.
"""
function _is_float_variable(node::SyntaxNode, name::String, followed::Followed)::Bool
    updates = Declaration[]
    passed = Tuple{UInt, String}[]
    for scope in _enclosing_scopes(node)
        key = (objectid(scope), name)
        key ∈ followed && return false
        push!(passed, key)
        declarations = _declarations(scope, name)
        if !all(declaration -> declaration.update, declarations)
            return _is_float_one_of(vcat(declarations, updates), passed, followed)
        end
        append!(updates, declarations)
    end
    return _is_float_one_of(updates, passed, followed)
end

"""
Whether one of the `declarations` is a float, while the variables of the `scopes`, each as the
scope and the name, are not followed again.
"""
function _is_float_one_of(declarations::Vector{Declaration}, scopes::Vector{Tuple{UInt, String}},
    followed::Followed)::Bool
    union!(followed, scopes)
    is_float = any(declaration -> _is_float_declaration(declaration, followed), declarations)
    setdiff!(followed, scopes)
    return is_float
end

function _is_float_declaration(declaration::Declaration, followed::Followed)::Bool
    if !isnothing(declaration.annotation)
        return is_float_type(declaration.annotation)
    end
    return !isnothing(declaration.value) && _is_float(declaration.value, followed)
end

"""
The declarations of the variable `name` in `scope`: its parameters, if it has some, and the
assignments in it, but not the ones in the scopes inside it, which are other variables. The
updates, like `x += 1`, of the scopes inside are there, though, if the scope does not have
the variable itself: they change this one.
"""
function _declarations(scope::SyntaxNode, name::String)::Vector{Declaration}
    found = Declaration[
        declaration
        for parameter in _parameters(scope)
        for declaration in _parameter_declarations(parameter, name)
    ]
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
        if _is_scope(child)
            append!(found, _updates_of_nested_scope(child, name))
            continue
        end
        declaration = _declaration_in(child, name)
        isnothing(declaration) || push!(found, declaration)
        _collect_declarations!(found, child, name)
    end
    return nothing
end

"""
The updates of the variable `name` in the scope `nested`, and in the ones inside it, if they
change the variable of the scope around: those of a scope that has the variable itself, as a
parameter or as an assignment, are the updates of that one. A module and a struct have no
variables of the scope around.
"""
function _updates_of_nested_scope(nested::SyntaxNode, name::String)::Vector{Declaration}
    kind(nested) ∈ KSet"module struct" && return Declaration[]
    declarations = _declarations(nested, name)
    return all(declaration -> declaration.update, declarations) ? declarations : Declaration[]
end

"The declaration of the variable `name` that is `node` itself, if it is one."
function _declaration_in(node::SyntaxNode, name::String)::Union{Declaration, Nothing}
    if kind(node) == K"=" && numchildren(node) == 2
        target, value = children(node)
        kind(target) == K"tuple" && return _declaration_of_tuple(target, value, name)
        return _declaration_of_target(target, name, value)
    elseif kind(node) == K"op=" && numchildren(node) == UPDATE_CHILDREN &&
        !is_broadcasting(node)
        # `x += 0.5`: an update of the variable, with the update itself as its value.
        declaration = _declaration_of_target(first(children(node)), name, node)
        isnothing(declaration) && return nothing
        return Declaration(declaration.annotation, node, true)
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
The declaration of the variable `name` in a destructuring, like `a, b = 0.5, 1`, where `target`
is the tuple on the left and `value` what is assigned. If the name is more than once in the
target, which is not realistic, the first one is the declaration.

The names have the values at the same position, if the value is a tuple, as far as there are
no splats. For any other value, like a call, the names are declared without a value: they hide
the variables of the scope around, but nothing shows that they are floats.
"""
function _declaration_of_tuple(target::SyntaxNode, value::Union{SyntaxNode, Nothing},
                               name::String)::Union{Declaration, Nothing}
    elements = children(target)
    if length(elements) == 1 && kind(first(elements)) == K"parameters"
        # The fields of an object, as in `(; x, y) = obj`.
        elements = children(first(elements))
    end
    for (element, element_value) in zip(elements, _matched_values(elements, value))
        declaration = _declaration_of_element(element, element_value, name)
        isnothing(declaration) || return declaration
    end
    return nothing
end

"""
The value that each of the `elements` of a destructuring is assigned, or `nothing` for the
ones that are not known: all of them if `value` is not a tuple, and, if it is, the elements
from the first splat on, on either side. `a, b = 1, 2, 3` ignores the extra values, as Julia
does.
"""
function _matched_values(elements::AbstractVector{SyntaxNode},
                         value::Union{SyntaxNode, Nothing})::Vector{Union{SyntaxNode, Nothing}}
    matched = Union{SyntaxNode, Nothing}[nothing for _ in elements]
    (isnothing(value) || kind(value) != K"tuple") && return matched
    for (index, (element, element_value)) in enumerate(zip(elements, children(value)))
        if kind(element) == K"..." || kind(element_value) == K"..."
            break
        end
        matched[index] = element_value
    end
    return matched
end

"""
The declaration of the variable `name` that an element of a destructuring is, with `value` as
the value that it is assigned, if it is known. A tuple inside is destructured too, and a
splat, like `rest...`, is a collection of the values: declared, but not a float.
"""
function _declaration_of_element(element::SyntaxNode, value::Union{SyntaxNode, Nothing},
                                 name::String)::Union{Declaration, Nothing}
    if kind(element) == K"tuple"
        return _declaration_of_tuple(element, value, name)
    elseif kind(element) == K"..." && numchildren(element) == 1
        rest = first(children(element))
        is_name = kind(rest) == K"Identifier" && string(rest) == name
        return is_name ? Declaration(nothing, nothing) : nothing
    end
    return _declaration_of_target(element, name, value)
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
