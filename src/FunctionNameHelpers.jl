"""
What the name of a method says about who chose it, for the rules about the names of
functions.
"""
module FunctionNameHelpers

using JuliaSyntax: SyntaxNode, children, kind, numchildren, @K_str, @KSet_str
using ..Properties: haschildren
using ..SyntaxNodeHelpers: find_descendants
using ..TypeAliasHelpers: BASE_TYPE_NAMES

export imported_names
export is_outer_constructor

"""
Whether the method named `func_name` is an outer constructor, which has the name of its
type: its name is one of the `known` types of the file, see `known_type_names`, or one of
`BASE_TYPE_NAMES`, or it has parameters, as in `UnitRange{T}(r) where {T} = ...`, which only
the constructor of a type can have. The types that are declared in other files, and are not
in that list, are not known.
"""
function is_outer_constructor(func_name::SyntaxNode, known::Set{String})::Bool
    if kind(func_name.parent) == K"curly"
        return true
    end
    name = string(func_name)
    return name in BASE_TYPE_NAMES || name in known
end

"""
The names that the `import` statements in the tree of `root` bring into the file: `show` of
`import Base: show` and of `import Base.show`, and `b` of `import M: a as b`. A method that
is written under such a name extends the function of the other module, so the name is not
chosen here.

Which module of the file imports a name is not looked at. `using M: f` does not count, as a
method of `f` cannot be added after it without the name of the module.
"""
function imported_names(root::SyntaxNode)::Set{String}
    names = Set{String}()
    for statement in find_descendants(n -> kind(n) == K"import", root)
        parts = children(statement)
        # In `import M: a, b` the names follow that of the module, and in `import A.b, C`
        # each part is a path of its own.
        if length(parts) == 1 && kind(first(parts)) == K":"
            foreach(part -> _add_name!(names, part), children(first(parts))[2:end])
        else
            foreach(part -> _add_name!(names, part), parts)
        end
    end
    return names
end

"Add the name that the path `part` of an `import` brings in, if it brings in one."
function _add_name!(names::Set{String}, part::SyntaxNode)::Nothing
    if kind(part) == K"as"
        push!(names, string(last(children(part))))
    elseif kind(part) == K"importpath" && haschildren(part)
        name = last(children(part))
        # `import Base.:(==)` quotes the operator.
        while kind(name) in KSet"quote parens" && numchildren(name) == 1
            name = first(children(name))
        end
        push!(names, string(name))
    end
    return nothing
end

end # module FunctionNameHelpers
