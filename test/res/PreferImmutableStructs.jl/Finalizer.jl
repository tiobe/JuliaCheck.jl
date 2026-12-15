# A call to `finalizer` needs a mutable object: it fails on a plain struct. Here only
# `release!` and its callers know that the `Handle` is the object that is finalized, so
# nothing in this file is reported.
mutable struct Handle
    pointer::Ptr{Cvoid}
end

mutable struct Connection
    socket::Int
    Connection(socket) = finalizer(close_connection, new(socket))
end

mutable struct Buffer
    capacity::Int
end

close_connection(connection) = nothing
release!(handle) = finalizer(close_connection, handle)
release!(Handle(C_NULL))
