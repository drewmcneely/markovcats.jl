# ============================================================
# Symbolic Expression Tree
# ============================================================
# A lightweight symbolic algebra for matrix-level expressions.
# No simplification -- just records the expression tree and
# renders to LaTeX.

abstract type SymExpr end

struct SymName <: SymExpr
    name::Symbol
    rows::Int
    cols::Int
end

struct SymProduct <: SymExpr
    left::SymExpr
    right::SymExpr
    rows::Int
    cols::Int
end

function SymProduct(a::SymExpr, b::SymExpr)
    a isa SymZeros && return SymZeros(a.rows, b.cols)
    b isa SymZeros && return SymZeros(a.rows, b.cols)
    a isa SymIdentity && return b
    b isa SymIdentity && return a
    a isa SymHCat && b isa SymVCat && a.left.cols == b.top.rows && return a.left * b.top + a.right * b.bottom
    a isa SymVCat && return SymVCat(a.top * b, a.bottom * b)
    b isa SymHCat && return SymHCat(a * b.left, a * b.right)
    SymProduct(a, b, a.rows, b.cols)
end

struct SymSum <: SymExpr
    left::SymExpr
    right::SymExpr
    rows::Int
    cols::Int
end
function SymSum(a::SymExpr, b::SymExpr)
    a isa SymZeros && return b
    b isa SymZeros && return a
    a isa SymVCat && b isa SymVCat && return SymVCat(a.top + b.top, a.bottom + b.bottom)
    a isa SymHCat && b isa SymHCat && return SymHCat(a.left + b.left, a.right + b.right)
    SymSum(a, b, a.rows, a.cols)
end

struct SymDiff <: SymExpr
    left::SymExpr
    right::SymExpr
    rows::Int
    cols::Int
end
SymDiff(a::SymExpr, b::SymExpr) = SymDiff(a, b, a.rows, a.cols)

struct SymTranspose <: SymExpr
    inner::SymExpr
    rows::Int
    cols::Int
end
function SymTranspose(a::SymExpr)
    a isa SymIdentity && return a
    a isa SymZeros && return a
    a isa SymVCat && return SymHCat(SymTranspose(a.top), SymTranspose(a.bottom))
    a isa SymHCat && return SymVCat(SymTranspose(a.left), SymTranspose(a.right))
    SymTranspose(a, a.cols, a.rows)
end

struct SymInverse <: SymExpr
    inner::SymExpr
    rows::Int
    cols::Int
end
function SymInverse(a::SymExpr)
    a isa SymIdentity && return a
    SymInverse(a, a.rows, a.cols)
end

struct SymZeros <: SymExpr
    rows::Int
    cols::Int
end

struct SymIdentity <: SymExpr
    rows::Int
    cols::Int
end
SymIdentity(n::Int) = SymIdentity(n, n)

struct SymVCat <: SymExpr
    top::SymExpr
    bottom::SymExpr
    rows::Int
    cols::Int
end
SymVCat(a::SymExpr, b::SymExpr) = SymVCat(a, b, a.rows + b.rows, a.cols)

struct SymHCat <: SymExpr
    left::SymExpr
    right::SymExpr
    rows::Int
    cols::Int
end
SymHCat(a::SymExpr, b::SymExpr) = SymHCat(a, b, a.rows, a.cols + b.cols)

# ---- Operator overloads ----

Base.:*(a::SymExpr, b::SymExpr) = SymProduct(a, b)
Base.:+(a::SymExpr, b::SymExpr) = SymSum(a, b)
Base.:-(a::SymExpr, b::SymExpr) = SymDiff(a, b)
Base.adjoint(a::SymExpr) = SymTranspose(a)
Base.inv(a::SymExpr) = SymInverse(a)
Base.size(a::SymExpr) = (a.rows, a.cols)
Base.size(a::SymExpr, i::Int) = i == 1 ? a.rows : a.cols
Base.vcat(a::SymExpr, b::SymExpr) = SymVCat(a, b)
Base.hcat(a::SymExpr, b::SymExpr) = SymHCat(a, b)

# ---- LaTeX rendering ----

to_latex(s::SymName) = string(s.name)
to_latex(s::SymZeros) = "\\mathbf{0}"
to_latex(s::SymIdentity) = "\\mathbf{I}"
to_latex(s::SymProduct) = _parens_prod(s.left) * " " * _parens_prod(s.right)
to_latex(s::SymSum) = to_latex(s.left) * " + " * to_latex(s.right)
to_latex(s::SymDiff) = to_latex(s.left) * " - " * _parens_sum(s.right)
to_latex(s::SymTranspose) = _parens_atom(s.inner) * "^{\\top}"
to_latex(s::SymInverse) = _parens_atom(s.inner) * "^{-1}"
to_latex(s::SymVCat) = "\\begin{bmatrix} " * to_latex(s.top) * " \\\\ " * to_latex(s.bottom) * " \\end{bmatrix}"
to_latex(s::SymHCat) = "\\begin{bmatrix} " * to_latex(s.left) * " & " * to_latex(s.right) * " \\end{bmatrix}"

# Parenthesization: wrap sums/diffs when inside products or exponents
_parens_prod(s::Union{SymSum, SymDiff}) = "\\left(" * to_latex(s) * "\\right)"
_parens_prod(s::SymExpr) = to_latex(s)

_parens_sum(s::Union{SymSum, SymDiff}) = "\\left(" * to_latex(s) * "\\right)"
_parens_sum(s::SymExpr) = to_latex(s)

_parens_atom(s::Union{SymSum, SymDiff, SymProduct}) = "\\left(" * to_latex(s) * "\\right)"
_parens_atom(s::SymExpr) = to_latex(s)

# REPL display
Base.show(io::IO, s::SymExpr) = print(io, to_latex(s))
Base.show(io::IO, ::MIME"text/latex", s::SymExpr) = print(io, "\$\$ ", to_latex(s), " \$\$")

# ============================================================
# Symbolic Gaussian Kernel
# ============================================================

struct SymbolicGaussStateSpace
    dimension::Int
end

struct SymbolicGaussianKernel
    map::SymExpr
    mean::SymExpr
    covariance::SymExpr
end

Base.show(io::IO, ::MIME"text/latex", k::SymbolicGaussianKernel) =
    print(io, "\$\$ \\mathcal{N}\\left(", to_latex(k.map), "\\cdot x + ",
            to_latex(k.mean), ",\\;", to_latex(k.covariance), "\\right) \$\$")

# ---- Convenience constructors ----

sym_linear(M::SymExpr) = SymbolicGaussianKernel(M, SymZeros(size(M, 1), 1), SymZeros(size(M, 1), size(M, 1)))
sym_affine(M::SymExpr, b::SymExpr) = SymbolicGaussianKernel(M, b, SymZeros(size(M, 1), size(M, 1)))
sym_state(μ::SymExpr, Σ::SymExpr) = SymbolicGaussianKernel(SymZeros(size(μ, 1), 0), μ, Σ)

# ============================================================
# Markov Category Instance
# ============================================================

@instance ThMarkovCategoryWithConditionals{SymbolicGaussStateSpace, SymbolicGaussianKernel} begin

    dom(f::SymbolicGaussianKernel) = SymbolicGaussStateSpace(size(f.map, 2))
    codom(f::SymbolicGaussianKernel) = SymbolicGaussStateSpace(size(f.map, 1))

    id(X::SymbolicGaussStateSpace) = sym_linear(SymIdentity(X.dimension))

    function compose(f::SymbolicGaussianKernel, g::SymbolicGaussianKernel)
        M = g.map * f.map
        μ = g.map * f.mean + g.mean
        Σ = g.map * f.covariance * g.map' + g.covariance
        SymbolicGaussianKernel(M, μ, Σ)
    end

    # munit() = SymbolicGaussStateSpace(0)
    munit(::Type{SymbolicGaussStateSpace}) = SymbolicGaussStateSpace(0)

    otimes(X::SymbolicGaussStateSpace, Y::SymbolicGaussStateSpace) = SymbolicGaussStateSpace(X.dimension + Y.dimension)

    function otimes(f::SymbolicGaussianKernel, g::SymbolicGaussianKernel)
        nf_out, nf_in = size(f.map)
        ng_out, ng_in = size(g.map)
        M = vcat(hcat(f.map, SymZeros(nf_out, ng_in)),
                 hcat(SymZeros(ng_out, nf_in), g.map))
        μ = vcat(f.mean, g.mean)
        nf_cov = size(f.covariance, 1)
        ng_cov = size(g.covariance, 1)
        Σ = vcat(hcat(f.covariance, SymZeros(nf_cov, ng_cov)),
                 hcat(SymZeros(ng_cov, nf_cov), g.covariance))
        SymbolicGaussianKernel(M, μ, Σ)
    end

    function braid(X::SymbolicGaussStateSpace, Y::SymbolicGaussStateSpace)
        nx, ny = X.dimension, Y.dimension
        M = vcat(hcat(SymZeros(ny, nx), SymIdentity(ny)),
                 hcat(SymIdentity(nx), SymZeros(nx, ny)))
        sym_linear(M)
    end

    function mcopy(X::SymbolicGaussStateSpace)
        n = X.dimension
        M = vcat(SymIdentity(n), SymIdentity(n))
        sym_linear(M)
    end

    delete(X::SymbolicGaussStateSpace) = sym_linear(SymZeros(0, X.dimension))

    function cond(A::SymbolicGaussStateSpace, X::SymbolicGaussStateSpace, Y::SymbolicGaussStateSpace, f::SymbolicGaussianKernel)
        na, nx, ny = A.dimension, X.dimension, Y.dimension

        # Projection matrices replace array slicing
        Πx = hcat(SymIdentity(nx), SymZeros(nx, ny))
        Πy = hcat(SymZeros(ny, nx), SymIdentity(ny))

        Fxa = Πx * f.map
        Fya = Πy * f.map

        vx = Πx * f.mean
        vy = Πy * f.mean

        Pxx = Πx * f.covariance * Πx'
        Pxy = Πx * f.covariance * Πy'
        Pyx = Πy * f.covariance * Πx'
        Pyy = Πy * f.covariance * Πy'

        K = Pxy * inv(Pyy)
        new_F = hcat(Fxa - K * Fya, K)
        new_v = vx - K * vy
        new_P = Pxx - K * Pyx

        SymbolicGaussianKernel(new_F, new_v, new_P)
    end
end

otimes(a::SymbolicGaussianKernel, b::SymbolicGaussianKernel, rest::SymbolicGaussianKernel...) =
      foldl(otimes, rest; init=otimes(a, b))

otimes(a::SymbolicGaussStateSpace, b::SymbolicGaussStateSpace, rest::SymbolicGaussStateSpace...) =
  foldl(otimes, rest; init=otimes(a, b))


# The following are functions to generate symbolic matrices procedurally
# for the expression-builder Pluto notebook.

function allocate_symbols(kernel_names::Vector{Symbol})
    mean_letters = [:μ, :ν, :ξ]
    cov_letters = [:P, :Q, :R, :S]

    result = Dict{Symbol, NamedTuple{(:map, :mean, :cov), Tuple{Symbol, Symbol, Symbol}}}()

    for (i, name) in enumerate(kernel_names)
        map_sym = Symbol(uppercase(string(name)))

        if i <= length(mean_letters)
            mean_sym = mean_letters[i]
        else
            mean_sym = Symbol("μ^{$(name)}")
        end

        if i <= length(cov_letters)
            cov_sym = cov_letters[i]
        else
            cov_sym = Symbol("P^{$(name)}")
        end

        result[name] = (map=map_sym, mean=mean_sym, cov=cov_sym)
    end
    result
end

function sym_block_matrix(base::Symbol, row_vars, col_vars)
  rows = map(row_vars) do r
      entries = [SymName(Symbol("$(base)_{$(r)$(c)}"), 1, 1) for c in col_vars]
      reduce(SymHCat, entries)
  end
  reduce(SymVCat, rows)
end

function sym_block_vector(base::Symbol, vars)
  entries = [SymName(Symbol("$(base)_{$(v)}"), 1, 1) for v in vars]
  reduce(SymVCat, entries)
end

function make_symbolic_kernel(name::Symbol, outputs, inputs, symbols)
      syms = symbols[name]
      n_out = length(outputs)
      n_in = length(inputs)

      if n_in == 0
          # State: no inputs, just mean and covariance
          mean = sym_block_vector(syms.mean, outputs)
          cov = sym_block_matrix(syms.cov, outputs, outputs)
          sym_state(mean, cov)
      else
          map = sym_block_matrix(syms.map, outputs, inputs)
          mean = sym_block_vector(syms.mean, outputs)
          cov = sym_block_matrix(syms.cov, outputs, outputs)
          SymbolicGaussianKernel(map, mean, cov)
      end
  end

function auto_generators(expr)
      parsed = parse_expr(expr)

      kernels = list_kernels(parsed)

      kernel_names = [k.name for k in kernels]
      symbols = allocate_symbols(kernel_names)

      hom_generators = Dict{Symbol, SymbolicGaussianKernel}()
      ob_generators = Dict{Symbol, SymbolicGaussStateSpace}()

      for k in kernels
          hom_generators[k.name] = make_symbolic_kernel(
              k.name, k.outputs, k.inputs, symbols)
          for v in vcat(k.outputs, k.inputs)
              ob_generators[v] = SymbolicGaussStateSpace(1)
          end
      end

      hom_generators, ob_generators
  end
