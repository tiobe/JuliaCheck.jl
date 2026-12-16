# Bad: the annotation is on the default value, so the parameter accepts any value
function connect(host, port = 5432::Int)  # Bad: positional parameter
    return (host, port)
end

function connect_with_timeout(host; timeout = 30.0::Float64)  # Bad: keyword parameter
    return (host, timeout)
end

format_price(amount, currency = "EUR"::String) = "$amount $currency"  # Bad: short form

function open_account(owner, balance = 0::Int, active = true::Bool)  # Bad: two parameters
    return (owner, balance, active)
end

function ship(order, carrier = default_carrier()::Carrier) where {Carrier}  # Bad: where
    return (order, carrier)
end

function weigh(parcel, unit = :kilogram::Symbol)::Float64  # Bad: with a return type
    return 1.0
end

macro log_event(message, level = :info::Symbol)  # Bad: macro
    return :(println($level, ": ", $message))
end

struct Printer
    copies::Int
end

function (printer::Printer)(document, color = false::Bool)  # Bad: callable object
    return (document, color)
end

function Base.show(io::IO, ::MIME"text/plain", invoice; width = 80::Int)  # Bad: qualified
    return print(io, invoice, width)
end

struct Reservation
    guests::Int

    function Reservation(guests = 1::Int)  # Bad: inner constructor
        return new(guests)
    end
end

function schedule_delivery(order, days = estimate_days(order)::Int)  # Bad: default is a call
    return (order, days)
end

# Bad: an anonymous function has the same mistake
price_with_tax = (amount; rate = 0.21::Float64) -> amount * (1 + rate)  # Bad: keyword

apply_discount = (amount, percentage = 10::Int) -> amount - percentage  # Bad: positional

shipping_label = function (order; carrier = "post"::String)  # Bad: anonymous function
    return (order, carrier)
end

map_prices = prices -> map((price; rate = 0.09::Float64) -> price * rate, prices)  # Bad: nested

parcel_label = function (parcel, format = "short"::String) where {Label}  # Bad: where
    return (parcel, format)
end

parcel_weight = function (parcel; unit = :kilogram::Symbol)::Float64  # Bad: return type
    return 1.0
end

parcel_cost = function (parcel, rate = 2.5::Float64)::Float64 where {Parcel}  # Bad: both
    return rate
end

# Good: the parameter has the annotation
function connect_good(host, port::Int = 5432)
    return (host, port)
end

function connect_good_with_timeout(host; timeout::Float64 = 30.0)
    return (host, timeout)
end

format_price_good(amount, currency::String = "EUR") = "$amount $currency"

# Good: no annotation at all, or an annotation without a default value
function open_account_good(owner, balance = 0, active::Bool)
    return (owner, balance, active)
end

function ship_good(order, carrier::Carrier) where {Carrier}
    return (order, carrier)
end

# Good: the parameter and its default value both have an annotation
function ship_checked(order, carrier::Carrier = default_carrier()::Carrier) where {Carrier}
    return (order, carrier)
end

# Good: a keyword parameter and its default value both have an annotation
function open_connection(host; port::Int = 5432::Int)
    return (host, port)
end

# Good: an unnamed parameter is annotated
function weigh_good(parcel, ::Symbol = :kilogram)
    return 1.0
end

# Good: a type assertion in the body, in a call or in an assignment
function lookup_price(prices, product)
    price = prices[product]::Float64
    return round(price; digits = 2::Int)
end

total = lookup_price(Dict(:apple => 1.5), :apple)::Float64
rounded = round(total; digits = 1::Int)

# Good: a default value that is a call with a keyword argument that has an annotation
function describe(order, summary = summarize(order; limit = 10::Int))
    return summary
end

# Good: anonymous functions with an annotated parameter, without a default, or without parameters
format_label = label -> uppercase(label::String)
price_with_tax_good = (amount; rate::Float64 = 0.21) -> amount * (1 + rate)
apply_discount_good = (amount, percentage::Int = 10) -> amount - percentage
default_currency = () -> "EUR"
shipping_label_good = function (order; carrier::String = "post")
    return (order, carrier)
end
parcel_label_good = function (parcel, format::String = "short") where {Label}
    return (parcel, format)
end
parcel_weight_good = function (parcel; unit::Symbol = :kilogram)::Float64
    return 1.0
end

# Good: a prefix `::` has no value to annotate, so the default is not a type assertion
function lazy_default(order, carrier = ::Carrier)
    return (order, carrier)
end

# Not reported: struct fields are outside the scope of this rule
Base.@kwdef struct Settings
    retries = 3::Int
end
