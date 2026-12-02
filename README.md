# MarkovCats.jl

An embedded DSL for expressing probabilistic models using the syntax of discrete probability, backed by Markov category theory. Write familiar equations like the Chapman-Kolmogorov equation; MarkovCats.jl compiles them into string diagrams and evaluates them in a chosen backend.

When the backend is Gaussian kernels, writing Bayes' rule in discrete-probability syntax automatically produces a Kalman filter.

## Installation

Requires Julia 1.13+.

```
git clone https://github.com/drewmcneely/markovcats.jl
cd markovcats.jl
julia --project=. -e 'using Pkg; Pkg.instantiate()'
```

## Quick Start

```julia
using MarkovCats

# Write a probabilistic program in discrete-probability syntax.
# Morphisms are written as conditional distributions: f(y|x)
# The Chapman-Kolmogorov equation denotes composition.
# Summation (∑) denotes marginalization.
# Division (/) denotes conditioning (Bayes' rule).

ex = :(begin
    prior( x₁ )      = ∑(x₀)( f(x₁|x₀) * posterior₀(x₀) )
    joint( x₁ , y₁ ) = g(y₁|x₁) * prior( x₁ )
    bayes( x₁ | y₁ ) = joint(x₁, y₁) / ∑(x₁)( joint(x₁, y₁) )
    posterior( x₁ )   = ∑(y₁)( bayes(x₁ | y₁) * meas(y₁) )
end)

# Instantiate the generators as Gaussian kernels.
# This turns the discrete-probability program into a Kalman filter.

hom_generators = Dict(
    :posterior₀ => 𝓝([1.0, 0.0], [1 0; 0 1]),       # initial state estimate
    :f          => GaussianKernel([0 -1; 1 0],         # state transition
                                  [0, 0],
                                  [0.1 0; 0 0.1]),
    :g          => GaussianKernel(Matrix{Float64}([1 0]),  # observation model
                                  Vector{Float64}([0]),
                                  [0.2;;]),
    :meas       => state(0.1),                         # measurement value
)

ob_generators = Dict(
    :x₀ => ℝ(2),
    :x₁ => ℝ(2),
    :y₁ => ℝ(1),
)

results = run_markov_program(GaussStateSpace, GaussianKernel,
                             ex, hom_generators, ob_generators)

# results is a Dict{Symbol, GaussianKernel} with entries for
# :prior, :joint, :bayes, and :posterior
results[:posterior].mean        # posterior state estimate
results[:posterior].covariance  # posterior covariance
```

## DSL Syntax

The DSL uses standard discrete-probability notation parsed from Julia expressions:

| Syntax | Meaning | Example |
|---|---|---|
| `f(y\|x)` | Morphism (Markov kernel) from x to y | `f(y\|x)` |
| `p(x)` | State (morphism from unit) | `prior(x)` |
| `a * b` | Product of kernels | `f(y\|x) * px(x)` |
| `∑(x)(...)` or `sum(x)(...)` | Marginalization over x | `∑(x)( f(y\|x) * px(x) )` |
| `a / ∑(x)(a)` | Conditioning (Bayes' rule) | `joint(x,y) / ∑(x)( joint(x,y) )` |
| `lhs = rhs` | Assignment (define a new kernel) | `py(y) = ∑(x)( f(y\|x) * px(x) )` |
| `begin ... end` | Block of sequential assignments | see examples |

Assignments within a block can reference earlier definitions, building up multi-step pipelines.

## Gaussian Backend

The Gaussian backend represents morphisms as affine-Gaussian kernels `(F, μ, Σ)` where the output given input `x` is distributed as `N(Fx + μ, Σ)`.

**Constructors:**

- `GaussianKernel(F, μ, Σ)` -- general affine-Gaussian kernel
- `𝓝(μ, Σ)` -- Gaussian distribution (state, no input)
- `state(v)` -- deterministic point mass
- `affine(A, b)` -- deterministic affine map
- `linear(A)` -- deterministic linear map

**State spaces:**

- `ℝ(n)` or `GaussStateSpace(n)` -- n-dimensional real state space

## Pipeline

The compilation pipeline converts DSL expressions into executable morphisms:

1. **Parse** -- Julia `Expr` is parsed into a `ParsedExpr` AST (`KernelExpr`, `SumExpr`, `ProductExpr`, `AssignmentExpr`, `BlockExpr`, `CondExpr`)
2. **Lower** -- each `ParsedExpr` is lowered into a Catlab `WiringDiagram`, with automatic insertion of copy (`mcopy`) and discard morphisms for variable sharing and marginalization
3. **Normalize** -- the wiring diagram is round-tripped through `FreeCartesianCategory` and `FreeMarkovCategory` HomExprs for normalization; conditionals are spliced in
4. **Evaluate** -- the symbolic HomExpr is evaluated in the chosen backend via GATlab's `functor()`

## Theory

The package implements Markov categories as defined in [Fritz (2020)](https://arxiv.org/abs/1908.07021), extending Catlab's `ThMonoidalCategoryWithDiagonals` with a `cond` operation for Bayesian conditioning. The DSL notation follows [Notation 2.8](https://arxiv.org/abs/1908.07021) from that paper.

The connection between this formalism and filtering algorithms (Bayes filter, Kalman filter) is developed in [Hidden Markov Models and the Bayes Filter in Categorical Probability](https://arxiv.org/abs/2401.14669).

## Status

Early-stage development. The Gaussian backend works for compositions, products, marginalization, and Bayesian conditioning. See `examples/kalman-filter.jl` for a working two-step Kalman filter.

Planned work includes a `@markov_program` macro for ergonomic syntax, iteration/recursion support, and additional backends.

## Development

```bash
# Run tests
julia --project=. -e 'using Pkg; Pkg.test()'

# Run Kalman filter example
julia --project=. examples/kalman-filter.jl
```
