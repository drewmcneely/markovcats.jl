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
Base.:(==)(a::BoolSemiring, b::BoolSemiring) = (a.val == b.val)
Base.show(io::IO, a::BoolSemiring) = show(io, a.val)

struct ProbSemiring{T<:Real} <: Semiring
    val::T
end
Base.:+(a::ProbSemiring{T}, b::ProbSemiring{T}) where T = ProbSemiring(a.val + b.val)
Base.:*(a::ProbSemiring{T}, b::ProbSemiring{T}) where T = ProbSemiring(a.val * b.val)
Base.zero(::Type{ProbSemiring{T}}) where T = ProbSemiring(zero(T))
Base.one(::Type{ProbSemiring{T}}) where T = ProbSemiring(one(T))
Base.:(==)(a::ProbSemiring{T}, b::ProbSemiring{T}) where T = (a.val == b.val)
Base.show(io::IO, a::ProbSemiring{T}) where T = show(io, a.val)

ProbRational = ProbSemiring{Rational{Int}}

struct RDistribution{R<:Semiring, T}
    dist::Dict{T,R}
end
fmap(f) = dra -> RDistribution(Dict([f(a) => p for (a,p) in dra.dist]))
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
end
