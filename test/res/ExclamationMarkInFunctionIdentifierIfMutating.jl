
# Bad
function reset_vector(vec::Vector{T})::Nothing where T <: Real  # bang omitted
    vec .= zero(T) # or zero(eltype(vec))
    return nothing
end

function field_changer(some_object::Thingie)
    some_object.field = 1
end

function array_changer(some_array::Vector{Int64})
    some_array[2] = 12
end

function array_changer_two(some_array::Vector{Int64})
    push!(some_array, 123)
end

function array_changer_three(some_array::Vector{Int64}, another::Int64)
    push!(some_array, another)
end

function _process_function(table::SymbolTableStruct, node::SyntaxNode)
    fname = get_func_name(node)
    if !isnothing(fname)
        if kind(fname) == K"Identifier"
            declare!(table, fname)
        end
    end
    enter_scope!(table)
    for arg in get_func_arguments(node)
        if kind(arg) == K"parameters"
            if ! haschildren(arg)
                return nothing
            end
            # The last argument in the list is itself a list, of named arguments.
            for arg in children(arg)
                _process_argument!(table, arg)
            end
        else
            _process_argument!(table, arg)
        end
    end
end

function args_1(a::Vector{Int64}, b::Vector{Int64})
    a[1] = 1
    b[2] = 2
end

function args_2(; a::Vector{Int64}, b::Vector{Int64})
    a[1] = 1
    b[2] = 2
end

function args_3(a::Vector{Int64}; b::Vector{Int64}, c::Vector{Int64})
    a[1] = 1
    b[2] = 2
    c[3] = 3
end

# Good
function args_0()
    println("something")
end

function set_from_array(a::Vector{Int64})::Int64
    b = a[1]
    return b
end

function reset_vector!(vec::Vector{T})::Nothing where T <: Real  # bang added
    vec .= zero(T) # or zero(eltype(vec))
    return nothing
end

function _node_is_in_scope(node::SyntaxNode, scp::Scope)::Bool
    symbol_id = _get_symbol_id(node)
    if haskey(scp, symbol_id)
        return node ∈ scp[symbol_id].all_nodes
    end
    return false
end

function _find_greenleaf(leaves::Vector{GreenLeaf}, pos::Int)::Union{GreenLeaf, Nothing}
    low = 1
    high = length(leaves)
    while low <= high
        mid_idx = low + (high - low) ÷ 2
        mid_leaf = leaves[mid_idx]
        mid_range = mid_leaf.range

        if pos in mid_range
            return mid_leaf
        elseif pos < mid_range.start
            high = mid_idx - 1
        else # pos > mid_range.stop
            low = mid_idx + 1
        end
    end
    return nothing
end

function _process_function!(table::SymbolTableStruct, node::SyntaxNode)
    fname = get_func_name(node)
    if !isnothing(fname)
        if kind(fname) == K"Identifier"
            declare!(table, fname)
        end
    end
    enter_scope!(table)
    for arg in get_func_arguments(node)
        if kind(arg) == K"parameters"
            if ! haschildren(arg)
                return nothing
            end
            # The last argument in the list is itself a list, of named arguments.
            for arg in children(arg)
                _process_argument!(table, arg)
            end
        else
            _process_argument!(table, arg)
        end
    end
end

# Function stubs have no body, so they cannot mutate anything.
function a_stub end

function a_stub_with_bang! end

# A call to a function without arguments does not mutate anything.
function calls_a_function_without_arguments(a::Int64)::Int64
    setup!()
    return a
end

# A method of a callable object has no name to put an exclamation mark on.
function (::CallableThing)(a::Vector{Int64})
    a[1] = 1
    return a
end

(::CallableThing)(a::Vector{Int64}, item::Int64) = push!(a, item)

function (callable::CallableThing)(a::Vector{Int64}, item::Int64)
    a[1] = item
    return a
end

function (callable::CallableThing{T})(a::Vector{T}) where {T}
    a[1] = zero(T)
    return a
end

function (::Type{CallableThing})(a::Vector{Int64})
    a[1] = 1
    return CallableThing()
end
