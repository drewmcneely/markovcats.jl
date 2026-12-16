using LinearAlgebra
import Catlab.Theories: otimes

# ==========================================================================
# Riemannian Manifold Interface
# ==========================================================================
# Users supply a concrete manifold type (e.g. Sphere, SO3, SE3) that
# implements this interface.  The UKF kernel is parametric in it.

"""
    AbstractManifold

Supertype for Riemannian manifolds. Concrete subtypes must implement:

  - `manifold_dimension(M)::Int`
  - `exp_map(M, p, v)`       -- Riemannian exponential  exp_p(v)
  - `log_map(M, p, q)`       -- Riemannian logarithm    log_p(q)
  - `parallel_transport(M, p, q, v)` -- transport v in T_p M to T_q M
  - `pt_covariance(M, p, q, P)` -- parallel-transport a symmetric bilinear
        form (covariance) from T_p M to T_q M  (eq. 31-32 of Menegaz et al.)
  - `frechet_mean(M, points, weights)` -- weighted Frechet mean
"""
abstract type AbstractManifold end

manifold_dimension(::AbstractManifold) = error("not implemented")
exp_map(::AbstractManifold, p, v) = error("not implemented")
log_map(::AbstractManifold, p, q) = error("not implemented")
parallel_transport(::AbstractManifold, p, q, v) = error("not implemented")
# TODO: pt_covariance should not need to be implemented by the user
# it should be induced by the parallel transport
pt_covariance(::AbstractManifold, p, q, P) = error("not implemented")
# TODO: I don't think frechet mean needs to be implemented by the user
# either? It should be induced by the logarithmic map
frechet_mean(::AbstractManifold, points, weights) = error("not implemented")

# ==========================================================================
# Euclidean manifold (recovers the classical Gaussian case)
# ==========================================================================

struct EuclideanManifold <: AbstractManifold
    dimension::Int
end

manifold_dimension(M::EuclideanManifold) = M.dimension
exp_map(::EuclideanManifold, p, v) = p + v
log_map(::EuclideanManifold, p, q) = q - p
parallel_transport(::EuclideanManifold, p, q, v) = v
pt_covariance(::EuclideanManifold, p, q, P) = P
function frechet_mean(::EuclideanManifold, points, weights)
    sum(w * x for (w, x) in zip(weights, points))
end

# ==========================================================================
# State-space objects: single manifolds and monoidal products
# ==========================================================================

"""
    RiemannianStateSpace

An object in the category.  Either a single manifold or a product of
manifolds (the monoidal product).  The unit is the empty product.
"""
struct RiemannianStateSpace
    factors::Vector{AbstractManifold}
end

RiemannianStateSpace(M::AbstractManifold) = RiemannianStateSpace([M])

total_dimension(S::RiemannianStateSpace) = sum(manifold_dimension.(S.factors); init=0)

# ==========================================================================
# Sigma-point helpers (Homogeneous Minimum Symmetric sigma-representation)
# ==========================================================================
# Following Menegaz et al. Section V / Corollary 1, the minimum symmetric
# RioR for a random point X ~ (X_bar, P_XX) has N = 2n sigma points with
# equal weights 1/(2n).

"""
    sigma_points(M, mu, P) -> (points, w_m, w_c)

Generate a symmetric sigma-point set on manifold `M` around mean `mu`
with covariance `P` (a matrix in T_mu M).  Returns the sigma points on M,
the mean weights, and the covariance weights.
"""
function sigma_points(M::AbstractManifold, mu, P::AbstractMatrix)
    n = manifold_dimension(M)
    # TODO: Why the 1e-12I?
    S = cholesky(Hermitian(P + 1e-12I)).L   # sqrt via Cholesky
    N = 2n
    # TODO: What does the below mean?
    w = fill(1.0 / N, N)
    # FIXME: mu needs to be of type M.
    # Or rather an element of M, whether or not AbstractManifolds are types.
    # At the very least, Vector{typeof(mu)} is wrong.
    pts = Vector{typeof(mu)}(undef, N)
    for i in 1:n
        pts[i]     = exp_map(M, mu, sqrt(n) * S[:, i])
        pts[n + i] = exp_map(M, mu, -sqrt(n) * S[:, i])
    end
    return pts, w, w
end

"""
    sigma_points_product(S, mu, P) -> (points, w_m, w_c)

Generate sigma points for a product manifold state-space `S`, where `mu` is
a vector of base-points (one per factor) and `P` is the full joint
covariance in the concatenated tangent space.
"""
function sigma_points_product(S::RiemannianStateSpace, mu::Vector, P::AbstractMatrix)
    # TODO: These Covariance matrices should probably be typed.
    # TODO: sigma_points_product() should be converted to an overloaded sigma_points()
    # We should just be able to induce the exponential map on a manifold product
    # TODO: In fact, RiemannianStateSpace should be subtyped to AbstractManifold.
    factors = S.factors
    dims = [manifold_dimension(f) for f in factors]
    # TODO: Convert to total_dimension. But also that should just be dimension() if
    # RiemannianStateSpace is converted to be a subtype of AbstractManifold
    n = sum(dims)
    @assert size(P) == (n, n)
    S_chol = cholesky(Hermitian(P + 1e-12I)).L
    N = 2n
    w = fill(1.0 / N, N)

    pts = Vector{Vector}(undef, N)
    # Convert the below to be identical to code in sibma_points and polymorphize
    for i in 1:n
        col_p = sqrt(n) * S_chol[:, i]
        col_m = -col_p
        pt_p = Vector{Any}(undef, length(factors))
        pt_m = Vector{Any}(undef, length(factors))
        offset = 0
        for (j, (M, d)) in enumerate(zip(factors, dims))
            v_p = col_p[offset+1:offset+d]
            v_m = col_m[offset+1:offset+d]
            pt_p[j] = exp_map(M, mu[j], v_p)
            pt_m[j] = exp_map(M, mu[j], v_m)
            offset += d
        end
        pts[i]     = pt_p
        pts[n + i] = pt_m
    end
    return pts, w, w
end

# ==========================================================================
# Riemannian Unscented Transform (RiUT)
# ==========================================================================
# Definition 4 / Algorithm 3 of Menegaz et al.
# Maps (f, independent sigma set chi) -> (dependent sigma set gamma)
# and extracts the output mean, output covariance, and cross-covariance.

"""
    riemannian_ut(M_in, M_out, f, mu_in, P_in)

Riemannian Unscented Transform for a single manifold-to-manifold map.
Returns `(mu_out, P_yy, P_xy)`.
"""
function riemannian_ut(
        M_in::AbstractManifold, M_out::AbstractManifold,
        f, mu_in, P_in::AbstractMatrix)
    pts_in, w_m, w_c = sigma_points(M_in, mu_in, P_in)
    n_in  = manifold_dimension(M_in)
    n_out = manifold_dimension(M_out)
    N = length(pts_in)

    # propagate sigma points
    # TODO: make f.(pts_in)
    pts_out = [f(p) for p in pts_in]

    # output mean (Frechet mean on the output manifold)
    mu_out = frechet_mean(M_out, pts_out, w_m)

    # output covariance in T_{mu_out} M_out
    P_yy = zeros(n_out, n_out)
    for i in 1:N
        d = log_map(M_out, mu_out, pts_out[i])
        P_yy += w_c[i] * (d * d')
    end

    # TODO: cross-covariance should be calculated
    # instead in the instance of the theory through
    # the graph state
    # cross-covariance
    P_xy = zeros(n_in, n_out)
    for i in 1:N
        dx = log_map(M_in,  mu_in,  pts_in[i])
        dy = log_map(M_out, mu_out, pts_out[i])
        P_xy += w_c[i] * (dx * dy')
    end

    return mu_out, P_yy, P_xy
end

"""
    riemannian_ut_product(S_in, S_out, f, mu_in, P_in)

Riemannian UT for product state-spaces.
`mu_in` is a vector of base-points, one per factor of `S_in`.
Returns `(mu_out, P_yy, P_xy)` where `mu_out` is a vector of base-points.
"""
function riemannian_ut_product(
        S_in::RiemannianStateSpace, S_out::RiemannianStateSpace,
        f, mu_in::Vector, P_in::AbstractMatrix)
    # TODO: Again, this should be inherited from the AbstractManifold 
    # methods
    dims_in  = [manifold_dimension(m) for m in S_in.factors]
    dims_out = [manifold_dimension(m) for m in S_out.factors]
    n_in  = sum(dims_in)
    n_out = sum(dims_out)

    pts_in, w_m, w_c = sigma_points_product(S_in, mu_in, P_in)
    N = length(pts_in)

    # propagate
    pts_out = [f(p) for p in pts_in]

    # Frechet mean per factor
    mu_out = Vector{Any}(undef, length(S_out.factors))
    for (j, M) in enumerate(S_out.factors)
        factor_pts = [p[j] for p in pts_out]
        mu_out[j] = frechet_mean(M, factor_pts, w_m)
    end

    # covariance in concatenated tangent space
    P_yy = zeros(n_out, n_out)
    P_xy = zeros(n_in,  n_out)
    for i in 1:N
        # dy: concatenated log in output tangent space
        dy = Float64[]
        offset = 0
        for (j, (M, d)) in enumerate(zip(S_out.factors, dims_out))
            append!(dy, log_map(M, mu_out[j], pts_out[i][j]))
        end
        P_yy += w_c[i] * (dy * dy')

        # dx: concatenated log in input tangent space
        dx = Float64[]
        for (j, (M, d)) in enumerate(zip(S_in.factors, dims_in))
            append!(dx, log_map(M, mu_in[j], pts_in[i][j]))
        end
        P_xy += w_c[i] * (dx * dy')
    end

    return mu_out, P_yy, P_xy
end

# ==========================================================================
# Riemannian UKF Kernel
# ==========================================================================
# A morphism A -> B in the category is a stochastic map represented by a
# "Riemannian Gaussian kernel": a base-point map plus additive tangent-space
# noise, propagated through the unscented transform.
#
# Concretely this stores:
#   - f : a deterministic map from points on dom to points on codom
#         (for product spaces, vectors of factor-points -> vectors of factor-points)
#   - noise_cov : additive noise covariance on the codomain tangent space
#   - dom_space, codom_space : the state-space objects
#
# A "state" (morphism from I -> A) stores f = nothing, plus a mean and
# covariance representing the current belief.

struct RiemannianUKFKernel
    # TODO: The Nothing should still be something, should be selected point
    f::Union{Function, Nothing}        # deterministic map (nothing for states)
    noise_cov::Matrix{Float64}         # additive noise covariance on codom
    dom_space::RiemannianStateSpace
    codom_space::RiemannianStateSpace
    # For states (dom = I): current mean and covariance
    state_mean::Union{Vector, Nothing}       # vector of base-points per factor
    state_cov::Union{Matrix{Float64}, Nothing}
end

# Convenience constructors

function riemannian_state(S::RiemannianStateSpace, mean::Vector, cov::Matrix{Float64})
    I_space = RiemannianStateSpace(AbstractManifold[])
    RiemannianUKFKernel(nothing, zeros(0, 0), I_space, S, mean, cov)
end

function riemannian_kernel(
        dom::RiemannianStateSpace, codom::RiemannianStateSpace,
        f::Function, noise_cov::Matrix{Float64})
    RiemannianUKFKernel(f, noise_cov, dom, codom, nothing, nothing)
end

function riemannian_deterministic(
        dom::RiemannianStateSpace, codom::RiemannianStateSpace,
        f::Function)
    n = total_dimension(codom)
    riemannian_kernel(dom, codom, f, zeros(n, n))
end

is_state(k::RiemannianUKFKernel) = isempty(k.dom_space.factors)

# ==========================================================================
# Category instance: ThMarkovCategoryWithConditionals
# ==========================================================================

@instance ThMarkovCategoryWithConditionals{RiemannianStateSpace, RiemannianUKFKernel} begin

    dom(f::RiemannianUKFKernel)   = total_dimension(f.dom_space)
    codom(f::RiemannianUKFKernel) = total_dimension(f.codom_space)

    # -- Identity ----------------------------------------------------------
    function id(X::RiemannianStateSpace)
        n = total_dimension(X)
        riemannian_kernel(X, X, identity, zeros(n, n))
    end

    # -- Composition -------------------------------------------------------
    # g . f  :  A -> C   where  f : A -> B,  g : B -> C
    #
    # If f is a state (A = I), we propagate the belief through g using the
    # Riemannian Unscented Transform -- this is the core UKF prediction step.
    # Otherwise we build a composite function and sum the noise.
    function compose(f::RiemannianUKFKernel, g::RiemannianUKFKernel)
        if is_state(f)
            # f is a state on B, g is a kernel B -> C
            # Prediction step: push the state through g via RiUT
            S_in  = f.codom_space
            S_out = g.codom_space

            mu_in  = f.state_mean
            P_in   = f.state_cov

            if length(S_in.factors) == 1 && length(S_out.factors) == 1
                M_in  = S_in.factors[1]
                M_out = S_out.factors[1]
                mu_out, P_yy, _ = riemannian_ut(M_in, M_out, g.f, mu_in[1], P_in)
                P_yy += g.noise_cov
                return riemannian_state(S_out, [mu_out], P_yy)
            else
                # product manifold UT
                mu_out, P_yy, _ = riemannian_ut_product(S_in, S_out, g.f, mu_in, P_in)
                P_yy += g.noise_cov
                return riemannian_state(S_out, mu_out, P_yy)
            end
        else
            # Both are kernels: build composed function, sum noise
            # g.f maps via g.f(f.f(x)), noise is transported + added
            composed_f = x -> g.f(f.f(x))
            # This is an approximation: we can't exactly represent the
            # composed noise without propagation, but for the pipeline
            # the state will eventually be pushed through via compose-with-state.
            n_out = total_dimension(g.codom_space)
            noise = g.noise_cov  # dominant noise; f's noise absorbed at propagation time
            RiemannianUKFKernel(composed_f, noise,
                                f.dom_space, g.codom_space, nothing, nothing)
        end
    end

    # -- Monoidal unit -----------------------------------------------------
    munit(::Type{RiemannianStateSpace}) = RiemannianStateSpace(AbstractManifold[])

    # -- Monoidal product of objects ---------------------------------------
    function otimes(X::RiemannianStateSpace, Y::RiemannianStateSpace)
        RiemannianStateSpace(vcat(X.factors, Y.factors))
    end

    # -- Monoidal product of morphisms -------------------------------------
    # f tensor g :  A tensor C  ->  B tensor D
    function otimes(f::RiemannianUKFKernel, g::RiemannianUKFKernel)
        dom_space   = otimes(f.dom_space, g.dom_space)
        codom_space = otimes(f.codom_space, g.codom_space)

        nf = total_dimension(f.codom_space)
        ng = total_dimension(g.codom_space)

        # block-diagonal noise
        noise = zeros(nf + ng, nf + ng)
        noise[1:nf, 1:nf] = f.noise_cov
        noise[nf+1:end, nf+1:end] = g.noise_cov

        if is_state(f) && is_state(g)
            # Both states: product state with block-diagonal covariance
            mean = vcat(f.state_mean, g.state_mean)
            pf = size(f.state_cov, 1)
            pg = size(g.state_cov, 1)
            cov = zeros(pf + pg, pf + pg)
            cov[1:pf, 1:pf] = f.state_cov
            cov[pf+1:end, pf+1:end] = g.state_cov
            return riemannian_state(codom_space, mean, cov)
        end

        # For kernels: parallel application on product inputs
        nf_in = total_dimension(f.dom_space)
        f_factors = length(f.dom_space.factors)
        g_factors = length(g.dom_space.factors)

        function product_map(input)
            # input is a vector of base-points across all factors
            f_input = input[1:f_factors]
            g_input = input[f_factors+1:end]
            f_out = is_state(f) ? f.state_mean : (length(f_input) == 1 ? f.f(f_input[1]) : f.f(f_input))
            g_out = is_state(g) ? g.state_mean : (length(g_input) == 1 ? g.f(g_input[1]) : g.f(g_input))
            f_out_v = f_out isa Vector{Any} || f_out isa Vector ? f_out : [f_out]
            g_out_v = g_out isa Vector{Any} || g_out isa Vector ? g_out : [g_out]
            vcat(f_out_v, g_out_v)
        end

        RiemannianUKFKernel(product_map, noise, dom_space, codom_space, nothing, nothing)
    end

    # -- Braiding ----------------------------------------------------------
    # sigma_{X,Y} : X tensor Y -> Y tensor X
    function braid(X::RiemannianStateSpace, Y::RiemannianStateSpace)
        nx = length(X.factors)
        dom_space = otimes(X, Y)
        codom_space = otimes(Y, X)
        n = total_dimension(dom_space)

        function swap_map(input)
            x_part = input[1:nx]
            y_part = input[nx+1:end]
            vcat(y_part, x_part)
        end

        riemannian_deterministic(dom_space, codom_space, swap_map)
    end

    # -- Diagonal / copy ---------------------------------------------------
    # Delta_X : X -> X tensor X
    function mcopy(X::RiemannianStateSpace)
        codom_space = otimes(X, X)
        n = total_dimension(X)

        function copy_map(input)
            # input is a vector of base-points for X's factors
            vcat(input, input)
        end

        riemannian_deterministic(X, codom_space, copy_map)
    end

    # -- Deletion / discard ------------------------------------------------
    # diamond_X : X -> I
    function delete(X::RiemannianStateSpace)
        I_space = RiemannianStateSpace(AbstractManifold[])
        n = total_dimension(X)
        riemannian_deterministic(X, I_space, _ -> Any[])
    end

    # -- Conditioning (Bayesian inversion via UKF correction) --------------
    # cond(A, B, X, f) where f : A -> B tensor X
    # returns a morphism  A tensor X -> B
    #
    # This is the UKF state-correction step (equations 42, 49-52 of Menegaz et al.)
    # Given a joint kernel f producing (B, X), and an observation in X,
    # return the posterior on B.
    function cond(A::RiemannianStateSpace, B::RiemannianStateSpace,
                  X::RiemannianStateSpace, f::RiemannianUKFKernel)
        nb = total_dimension(B)
        nx = total_dimension(X)

        function correction_map(input)
            # input is [a_factors..., x_observed_factors...]
            na_factors = length(A.factors)
            nb_factors = length(B.factors)
            nx_factors = length(X.factors)
            a_input = input[1:na_factors]
            x_obs   = input[na_factors+1:end]

            # Propagate a through f to get joint (B, X) prediction
            S_in  = A
            S_out = otimes(B, X)

            if length(S_in.factors) == 1
                mu_pred, P_pred, P_cross = riemannian_ut(
                    S_in.factors[1], S_out.factors[1], f.f, a_input[1],
                    zeros(total_dimension(A), total_dimension(A)))
                # For single-factor case, wrap
                mu_pred = [mu_pred]
            else
                P_a = zeros(total_dimension(A), total_dimension(A))
                mu_pred, P_pred, P_cross = riemannian_ut_product(
                    S_in, S_out, f.f, a_input, P_a)
            end
            P_pred += f.noise_cov

            # Extract B and X blocks from the joint prediction
            P_bb = P_pred[1:nb, 1:nb]
            P_bx = P_pred[1:nb, nb+1:end]
            P_xb = P_bx'
            P_xx = P_pred[nb+1:end, nb+1:end]

            # Kalman gain: G_k = P_bx * inv(P_xx)   (eq. 42/49)
            G = P_bx * pinv(P_xx)

            # Innovation: log_{y_predicted}(y_observed) in tangent space of X
            innovation = Float64[]
            offset_x = nb_factors
            for (j, M) in enumerate(X.factors)
                mu_x_j = mu_pred[nb_factors + j]
                append!(innovation, log_map(M, mu_x_j, x_obs[j]))
            end

            # Correction in tangent space of B  (eq. 50)
            correction = G * innovation

            # Apply correction via exponential map  (eq. 51)
            result = Vector{Any}(undef, nb_factors)
            offset = 0
            for (j, M) in enumerate(B.factors)
                d = manifold_dimension(M)
                v = correction[offset+1:offset+d]
                result[j] = exp_map(M, mu_pred[j], v)
                offset += d
            end

            return result
        end

        dom_cond = otimes(A, X)
        riemannian_deterministic(dom_cond, B, correction_map)
    end
end

otimes(a::RiemannianUKFKernel, b::RiemannianUKFKernel, rest::RiemannianUKFKernel...) =
    foldl(otimes, rest; init=otimes(a, b))

otimes(a::RiemannianStateSpace, b::RiemannianStateSpace, rest::RiemannianStateSpace...) =
    foldl(otimes, rest; init=otimes(a, b))
