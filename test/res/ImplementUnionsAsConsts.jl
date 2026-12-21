module implement_unions_as_consts

module BadStyle

    MyUnion = Union{Nothing, Int64}  # Bad: a union that is not a const
    Optional = Union{T, Nothing} where T  # Bad: a where clause does not make it a const
    Pair = Union{T, S} where {T, S}  # Bad: nor do many where clauses
    Annotated::Type = Union{Nothing, Int64}  # Bad: the annotation does not make it a const
    global GlobalUnion = Union{Nothing, Int64}  # Bad: global is not const
    Empty = Union{}  # Bad: the empty union

    if Sys.WORD_SIZE == 32
        WordUnion = Union{Int32, Nothing}  # Bad: in an if
    else
        WordUnion = Union{Int64, Nothing}  # Bad: in the else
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

    # A name with parameters is a const, whatever the keyword says.
    ParameterizedUnion{T} = Union{T, Nothing}

    # A union that has no name is not a variable: it is fine in a type.
    struct MyStruct
        member_x::Union{Nothing, Int64}
        member_y::MyUnion
    end

    get_member_x(my_struct::MyStruct)::Union{Nothing, Int64} = my_struct.member_x
    function set_member_x(my_struct::MyStruct, value::Union{Nothing, Int64})::MyStruct
        return MyStruct(value, my_struct.member_y)
    end
    is_missing_or_nothing(value) = value isa Union{Missing, Nothing}

    # A variable of a function cannot be a const.
    function local_union()
        LocalUnion = Union{Nothing, Int64}
        return LocalUnion
    end

    # Another type is the business of `variables-containing-types-must-be-const`.
    OtherType = Vector{Int64}

end  # module GoodStyle

end  # module implement_unions_as_consts
