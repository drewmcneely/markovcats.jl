module MarkovCats
using Base: show

export ThMarkovcategoryWithConditionals, FreeMarkovCategory

export GaussStateSpace, ℝ, GaussianKernel
export 𝓝, Gaussian, state, affine, linear

export BoolSemiring, TropSemiring, Semifield, ProbRational, ProbFloat
export SemiringMonadModel, RKernel, RDistribution, semiringstate

export AbstractManifold, EuclideanManifold
export RiemannianStateSpace, RiemannianUKFKernel
export riemannian_state, riemannian_kernel, riemannian_deterministic
export manifold_dimension, exp_map, log_map, parallel_transport, pt_covariance, frechet_mean

export run_markov_program
export @markov

include("types.jl")

include("parsedexpr/types.jl")
include("parsedexpr/printing.jl")
include("parsedexpr/constructors.jl")
include("parsedexpr/helpers.jl")
include("parsedexpr/parsing.jl")

include("wiringdiagram/parsing.jl")
include("wiringdiagram/printing.jl")

include("homexpr/theory.jl")
include("homexpr/parsing.jl")

include("categories/gauss.jl")
include("categories/symbolic-gauss.jl")
include("categories/riemannian-ukf.jl")
include("categories/semiringmonads.jl")

include("pipeline.jl")
include("backend/types.jl")
include("backend/parsing.jl")

include("macros.jl")

end # module
