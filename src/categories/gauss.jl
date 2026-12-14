using LinearAlgebra
import Catlab.Theories: otimes

struct GaussStateSpace
    dimension::Int
end

ℝ = GaussStateSpace

struct GaussianKernel
    map::Matrix{Float64}
    mean::Vector{Float64}
    covariance::Matrix{Float64}
    function GaussianKernel(map, mean, covariance)
        map = Matrix{Float64}(map)
        mean = Vector{Float64}(mean)
        covariance = Matrix{Float64}(covariance)
        (codom, dom) = size(map)
        @assert length(mean) == codom
        @assert size(covariance) == (codom, codom)
        new(Float64.(map), Float64.(mean), Float64.(covariance))
    end
end

𝓝(μ,Σ) = GaussianKernel( Matrix{Float64}(undef, length(μ), 0), μ, Σ)
𝓝(μ::Number, σ::Number) = 𝓝([μ], [σ;;])
Gaussian = 𝓝

state(v::AbstractVector) = 𝓝(v, zeros(Float64, length(v), length(v)))
state(v::Number) = state([v])
affine(A, b) = GaussianKernel(A, b, zeros(Float64, length(b), length(b)))
linear(A) = affine(A, zeros(Float64, size(A, 1)))

@instance ThMarkovCategoryWithConditionals{GaussStateSpace, GaussianKernel} begin

    # The two lines below work, but I'm not sure they're correct.
    # I'm trying out if GaussStateSpace works
    dom(f::GaussianKernel) = size(f.map, 2)
    codom(f::GaussianKernel) = size(f.map, 1)
    # dom(f) = GaussStateSpace(size(f.map, 2))
    # codom(f) = GaussStateSpace(size(f.map, 1))

    id(X::GaussStateSpace) = linear(Matrix{Float64}(LinearAlgebra.I, X.dimension, X.dimension))

    function compose(f::GaussianKernel, g::GaussianKernel)
        F, G = f.map, g.map
        μf, μg = f.mean, g.mean
        Σf, Σg = f.covariance, g.covariance
        M = G * F
        μ = G * μf + μg
        Σ = G * Σf * G' + Σg
        GaussianKernel(M, μ, Σ)
    end

    # munit() = GaussStateSpace(0)
    munit(::Type{GaussStateSpace}) = GaussStateSpace(0)

    otimes(X::GaussStateSpace, Y::GaussStateSpace) = GaussStateSpace(X.dimension + Y.dimension)

    function otimes(f::GaussianKernel, g::GaussianKernel)
        F, G = f.map, g.map
        μf, μg = f.mean, g.mean
        Σf, Σg = f.covariance, g.covariance
        M = [F zeros(size(F,1), size(G,2)); zeros(size(G,1), size(F,2)) G]
        μ = vcat(μf, μg)
        Σ = [Σf zeros(size(Σf,1), size(Σg,2)); zeros(size(Σg,1), size(Σf,2)) Σg]
        GaussianKernel(M, μ, Σ)
    end

    function braid(X::GaussStateSpace, Y::GaussStateSpace)
        IX = Matrix{Float64}(LinearAlgebra.I, X.dimension, X.dimension)
        IY = Matrix{Float64}(LinearAlgebra.I, Y.dimension, Y.dimension)
        Z1 = zeros(Matrix{Float64}, X.dimension, Y.dimension)
        Z2 = Z1'
        linear([Z1 IX; IY Z2])
    end

    function mcopy(X::GaussStateSpace)
        n = X.dimension
        IX = Matrix{Float64}(LinearAlgebra.I, n, n)
        linear(vcat(IX, IX))
    end

    delete(X::GaussStateSpace) = linear( Matrix{Float64}(undef, 0, X.dimension))

    function cond(A::GaussStateSpace, X::GaussStateSpace, Y::GaussStateSpace, f::GaussianKernel)
        na = A.dimension
        nx = X.dimension
        ny = Y.dimension

        F = f.map
        Fxa = F[1:nx, :]
        Fya = F[(nx+1):end, :]

        v = f.mean
        vx = v[1:nx]
        vy = v[(nx+1):end]

        P = f.covariance
        Pxx = P[1:nx, 1:nx]
        Pxy = P[1:nx, (nx+1):end]
        Pyx = Pxy'
        Pyy = P[(nx+1):end, (nx+1):end]

        new_Fxa = Fxa - Pxy*pinv(Pyy)*Fya
        new_Fxy = Pxy * pinv(Pyy)
        new_F = hcat(new_Fxa, new_Fxy)

        new_v = vx - Pxy * pinv(Pyy) * vy

        new_P = Pxx - Pxy * pinv(Pyy) * Pyx

        return GaussianKernel(new_F, new_v, new_P)
    end
end

otimes(a::GaussianKernel, b::GaussianKernel, rest::GaussianKernel...) =
  foldl(otimes, rest; init=otimes(a, b))

otimes(a::GaussStateSpace, b::GaussStateSpace, rest::GaussStateSpace...) =
  foldl(otimes, rest; init=otimes(a, b))
