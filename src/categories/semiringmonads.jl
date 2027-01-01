# TODO: Turn this into a GAT, and use the GATLab machinery for this
# In particular, for RKernel{R} to be a true @instance ThMarkovCategoryWithConditionals,
# the semiring R has to be a zerosumfree bounded distributive lattice that "admits conditionals",
# either as a semifield or through some other properties.
# Outlined in https://arxiv.org/pdf/2612.13292
abstract type Semiring <: Number end

struct BoolSemiring <: Semiring
    val::Bool
end
Base.:+(a::BoolSemiring, b::BoolSemiring) = BoolSemiring(a.val | b.val)
Base.:*(a::BoolSemiring, b::BoolSemiring) = BoolSemiring(a.val & b.val)
Base.zero(::Type{BoolSemiring}) = BoolSemiring(false)
Base.one(::Type{BoolSemiring}) = BoolSemiring(true)
Base.inv(a::BoolSemiring) = a
Base.:(==)(a::BoolSemiring, b::BoolSemiring) = (a.val == b.val)
Base.show(io::IO, a::BoolSemiring) = show(io, a.val)

struct Semifield{T<:Real} <: Semiring
    val::T
end
Base.:+(a::Semifield{T}, b::Semifield{T}) where T = Semifield(a.val + b.val)
Base.:*(a::Semifield{T}, b::Semifield{T}) where T = Semifield(a.val * b.val)
Base.inv(a::Semifield{T}) where T = Semifield(inv(a.val))
Base.zero(::Type{Semifield{T}}) where T = Semifield(zero(T))
Base.one(::Type{Semifield{T}}) where T = Semifield(one(T))
Base.:(==)(a::Semifield{T}, b::Semifield{T}) where T = (a.val == b.val)
Base.show(io::IO, a::Semifield{T}) where T = show(io, a.val)

ProbRational = Semifield{Rational{Int}}

struct TropSemiring <: Semiring
    val::Float64
end
Base.:+(a::TropSemiring, b::TropSemiring) = TropSemiring(min(a.val, b.val))
Base.:*(a::TropSemiring, b::TropSemiring) = TropSemiring(a.val + b.val)
Base.zero(::Type{TropSemiring}) = TropSemiring(Inf)
Base.one(::Type{TropSemiring}) = TropSemiring(0.0)
Base.inv(a::TropSemiring) = TropSemiring(-a.val)

# normalize(family::Dict{Y,BoolSemiring})::Dict{Y,BoolSemiring} where {Y} = family
semiring_sum(family::Dict{Y,R}) where {Y,R<:Semiring} = sum(values(family))
normalize(family::Dict{Y,R}) where {Y, R<:Semiring} = Dict([y => r * inv(semiring_sum(family)) for (y,r) in family])
# normalize(family::Dict{Y,TropSemiring})::Dict{Y,TropSemiring} where {Y} = Dict([y => r * inv(semiring_sum(family)) for (y,r) in family])

struct RDistribution{R<:Semiring, T}
    dist::Dict{T,R}
    # function RDistribution(dist)
    #     @assert semiring_sum([v for (k,v) in dist]) == one(R)
    #     new(dist)
    # end
end

""" fmap is a functorial map in the sense of Haskell
dra stands for D_R A, being that
fmap (f:: A -> B) :: D_R A -> D_R B
"""
function fmap(f)
    dra -> begin
        result = Dict()
        for (a, p) in dra.dist
            key = f(a)
            result[key] = get(result, key, zero(typeof(p))) + p
        end
        RDistribution(result)
    end
end

function μ(dd::RDistribution{R, RDistribution{R,T}}) where {R,T}
    weighted_dists = [Dict([val => p*q for (val, q) in d.dist]) for (d, p) in dd.dist]
    return RDistribution(mergewith(+, weighted_dists...))
end
η(::Type{R}, x) where R<:Semiring = RDistribution(Dict(x => one(R)))

struct RKernel{R<:Semiring,D,C}
    kernel::Function # :: D -> RDistribution{R,C}
end

# Helper function for flattening Tuple types for otimes
# This was given to me by Claude. I do not know how it or otimes() works.
# I mean I can kinda see how this works, along with otimes(). But it's a doozy
type_components(T::DataType) = T <: Tuple ? fieldtypes(T) : (T,)
width(T::DataType) = T <: Tuple ? fieldcount(T) : 1
to_components(x) = x isa Tuple ? x : (x,)
from_components(T, components) = T <: Tuple ? components : components[1]

struct SemiringMonadModel{R <: Semiring} end
@instance ThMarkovCategoryWithConditionals{DataType, RKernel{R}} [model::SemiringMonadModel{R}] where {R} begin
    dom(::RKernel{R,D,C}) where {R,D,C} = D
    codom(::RKernel{R,D,C}) where {R,D,C} = C

    id(X::DataType) = RKernel{R,X,X}( (x -> η(R,x)) )
    compose(f::RKernel{R,A,B}, g::RKernel{R,B,C}) = RKernel{R,A,C}(a -> μ(fmap(g.kernel)(f.kernel(a))))
    munit() = Tuple{}

    # This is all to flatten nested tuples
    function otimes(X::DataType, Y::DataType)
        cs = (type_components(X)..., type_components(Y)...)
        isempty(cs) ? Tuple{} : length(cs) == 1 ? only(cs) : Tuple{cs...}
    end

    function otimes(f::RKernel{R,A,B}, g::RKernel{R,X,Y}) where {A,B,X,Y}

        function laxator(dictf, dictg)
            result = Dict{Any, R}()
            for (a,p) in dictf
                for (b,q) in dictg
                    key = (to_components(a)..., to_components(b)...)
                    result[key] = get(result, key, zero(R)) + p*q
                end
            end
            return RDistribution(result)
        end

        function fg(ins)
            args = to_components(ins)
            argsf = args[1:width(A)]
            argsg = args[width(A)+1:end]

            outsf = f.kernel(from_components(A,argsf))
            outsg = g.kernel(from_components(X,argsg))
            return laxator(outsf.dist, outsg.dist)
        end
        AX = otimes(A,X)
        BY = otimes(B,Y)

        return RKernel{R, AX, BY}(fg)
    end

    function braid(X::DataType, Y::DataType)
        function f(ins)
            args = to_components(ins)
            x = args[1:width(X)]
            y = args[width(X)+1:end]
            outs = (y..., x...)
            return η(R, outs)
        end
        XY = otimes(X,Y)
        YX = otimes(Y,X)
        return RKernel{R, XY, YX}(f)
    end

    function mcopy(X::DataType)
        function f(x)
            xcomps = to_components(x)
            return η(R, (xcomps...,xcomps...))
        end
        XX = otimes(X,X)
        return RKernel{R, X, XX}(f)
    end

    function delete(X::DataType)
        function f(x)
            return η(R, ())
        end
        return RKernel{R, X, Tuple{}}(f)
    end

    function cond(A::DataType, B::DataType, X::DataType, f::RKernel{R}) where {R}
        function kernelx(ax)
            parts = to_components(ax)
            a_parts = parts[1:width(A)]
            x_parts = parts[width(A)+1:end]
            a = from_components(A, a_parts)
            kernel = f.kernel(a)

            family = Dict()
            for (bx, weight) in kernel.dist
                b_part = to_components(bx)[1:width(B)]
                x_part = to_components(bx)[width(B)+1:end]

                if x_part == x_parts
                    family[from_components(B, b_part)] = weight
                end
            end
            return RDistribution(normalize(family))
        end

        AX = otimes(A,X)
        return RKernel{R, AX, B}(kernelx)
    end
end
