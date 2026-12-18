module implement_unions_as_consts

module BadStyle

    struct MyStruct
        member_x::Union{Nothing, Int64}
        member_y::Union{Nothing, Int64}
    end

    get_member_x(my_struct::MyStruct)::Union{Nothing, Int64} = my_struct.member_x
    get_member_y(my_struct::MyStruct)::Union{Nothing, Int64} = my_struct.member_y
    function set_member_x(my_struct::MyStruct, value::Union{Nothing, Int64})::MyStruct
        return MyStruct(value, my_struct.member_y)
    end
    function set_member_y(my_struct::MyStruct, value::Union{Nothing, Int64})::MyStruct
        return MyStruct(my_struct.member_x, value)
    end

end   # module BadStyle

module GoodStyle

    """ Nullable integer."""
    const MyUnion = Union{Nothing, Int64}

    """ A `where` clause does not make it another kind of union."""
    const Optional = Union{T, Nothing} where T
    const Pair = Union{T, S} where {T, S}
    const ChainedPair = Union{T, S} where T where S

    """ The keyword `global` does not either, in any order."""
    global const GlobalUnion = Union{Nothing, Int64}
    const global OtherGlobalUnion = Union{Nothing, Int64}
    global const GlobalWhereUnion = Union{T, Nothing} where T

    # Not a single name, but the union is still the value of a const, as it was before.
    const FirstName, SecondName = Union{Nothing, Int64}

    struct MyStruct
        member_x::MyUnion
        member_y::MyUnion
    end

    get_member_x(my_struct::MyStruct)::MyUnion = my_struct.member_x
    get_member_y(my_struct::MyStruct)::MyUnion = my_struct.member_y
    function set_member_x(my_struct::MyStruct, value::MyUnion)::MyStruct
        return MyStruct(value, my_struct.member_y)
    end
    function set_member_y(my_struct::MyStruct, value::MyUnion)::MyStruct
        return MyStruct(my_struct.member_x, value)
    end

end  # module GoodStyle

end  # module implement_unions_as_consts
