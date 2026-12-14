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
