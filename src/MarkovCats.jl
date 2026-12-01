module MarkovCats
using Base: show

export plot
export parse_expr, to_wiring_diagram, run_markov_program, to_homexpr_env
export FreeMarkovCategory

export GaussStateSpace, GaussianKernel
export 𝓝, Gaussian, state, affine, linear

export evaluate_markov_expr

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

include("pipeline.jl")
include("backend/types.jl")
include("backend/parsing.jl")

end # module
