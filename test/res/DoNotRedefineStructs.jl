# Bad: the same struct is defined twice
struct Customer
    name::String
end

struct Customer  # Bad: second definition
    identifier::Int
end

# Bad: a mutable struct and a struct have the same name; only the later one is reported
mutable struct Invoice
    total::Float64
end

struct Invoice  # Bad: redefines the mutable struct above
    total::Float64
end

# Bad: a parametric struct, defined again without its type parameter and with a supertype
struct Account{T}
    balance::T
end

struct Account <: AbstractAccount  # Bad: same name as the parametric struct above
    balance::Float64
end

# Bad: three definitions; each later one is reported and refers to the first definition
struct Shipment
    weight::Float64
end

struct Shipment  # Bad: second definition
    volume::Float64
end

struct Shipment  # Bad: third definition
    destination::String
end

# Bad: redefined inside a module
module Billing

struct Tariff
    rate::Float64
end

struct Tariff  # Bad: second definition in the module
    rate::Int
end

end # module Billing

# Bad: defined at the top of the file and again in a branch of an if
struct Warehouse
    capacity::Int
end

if isdefined(Main, :EXTENDED)
    struct Warehouse  # Bad: redefines the struct defined above
        capacity::Float64
    end
end

# Bad: the second definition is in a loop
struct Supplier
    name::String
end

for _ in 1:3
    struct Supplier  # Bad: redefines the struct defined above
        name::Symbol
    end
end

# Bad: a definition inside a macro call is still a definition
struct Delivery
    address::String
end

@static if true
    struct Delivery  # Bad: redefines the struct defined above
        address::Symbol
    end
end

# Bad: nested alternatives are alternatives of each other, but not of the struct above
struct Region
    code::String
end

if isdefined(Main, :EXTENDED)
    if Sys.iswindows()
        struct Region  # Bad: redefines the struct defined above
            code::Char
        end
    else
        struct Region  # Bad: also redefines the struct defined above, and only that one
            code::Symbol
        end
    end
end

# Bad: two definitions in the same branch; the else branch is an alternative to both
if Sys.iswindows()
    struct Zone
        offset::Int
    end

    struct Zone  # Bad: same branch as the definition above
        offset::Float64
    end
else
    struct Zone
        offset::Symbol
    end
end

# Bad: a definition after an if is not an alternative to the definitions in the if
if Sys.iswindows()
    struct Item
        sku::Int
    end
else
    struct Item
        sku::String
    end
end

struct Item  # Bad: redefines the struct of the if, whichever branch was taken
    sku::Symbol
end

# Good: every struct has one definition
struct Product
    name::String
end

struct Category
    name::String
end

# Good: the same name in different modules
module Sales

struct Order
    total::Float64
end

end # module Sales

module Returns

struct Order
    total::Float64
end

end # module Returns

# Good: the same name in the file and in a module is not a redefinition
struct Warranty
    months::Int
end

module Insurance

struct Warranty
    months::Int
end

end # module Insurance

# Good: the definition is chosen in an if, an elseif and an else branch
if Sys.iswindows()
    struct Platform
        path_separator::Char
    end
elseif Sys.isapple()
    struct Platform
        path_separator::String
    end
else
    struct Platform
        path_separator::Symbol
    end
end

# Good: the definition is chosen in ifs that are nested in the branches of another if
if Sys.iswindows()
    if Sys.WORD_SIZE == 64
        struct Currency
            cents::Int64
        end
    else
        struct Currency
            cents::Int32
        end
    end
elseif Sys.isapple()
    struct Currency
        cents::Float64
    end
else
    if isdefined(Main, :EXTENDED)
        struct Currency
            cents::BigInt
        end
    else
        struct Currency
            cents::Symbol
        end
    end
end

# Good: a struct defined once in a loop
for _ in 1:3
    struct Receipt
        total::Float64
    end
end

# Good: a struct defined in quoted code is not defined in this file
generated = quote
    struct Customer
        name::String
    end
end

# Good: the names of generated structs are interpolated, so they are not known
for period in (:Year, :Month)
    @eval struct $period
        value::Int
    end
end

for period in (:Day, :Hour)
    @eval struct $period
        value::Int
    end
end

for number in 1:2
    @eval struct $(Symbol(:Period, number))
        value::Int
    end
end

# Good: a struct is not an abstract type or a function with the same name
abstract type Pricing end
function Product(name::String, category::Category)
    return Product(name)
end
