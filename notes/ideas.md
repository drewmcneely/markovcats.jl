# Ideas and Future Directions

Notes from brainstorming session, 2026-12-13.

## 1. Fixed-Interval Smoothing Example

Implement the fixed-interval smoother from Section 4 of the categorical HMM paper
(Fritz, Klingler, McNeely, Shah-Mohammed, Wang). The key structures:

- **Forward algorithm** (Prop 4.4): The morphisms alpha_t satisfy the recursion
  alpha_t = (g_t otimes id) . copy . f_t . alpha_{t-1}, building up
  I -> Y_{[t]} otimes X_t.
- **Backward algorithm** (Prop 4.6): The morphisms beta_t : X_t -> Y_{(t,n]}
  satisfy beta_t = (g_{t+1} otimes beta_{t+1}) . copy . f_{t+1}.
- **Fixed-interval smoother** (Prop 4.9/4.11): The instantiated Bayes smoother
  IBS_t^n uses the recursion IBS_t = cond(f_{t+1} . copy) composed with IBF_t,
  then composed with IBS_{t+1}. Base case: IBS_n = IBF_n.
- In **Gauss**, this recovers the **Rauch-Tung-Striebel (RTS) smoother**
  (Section 4.3.2), with parameters:
    - Joint state: (x_t, x_tilde_{t+1}) ~ N(a_t, S_t) where
      a_t = (m_t, m_tilde_{t+1}), S_t = [[P_t, P_t A_{t+1}^T], [A_{t+1} P_t, P_tilde_{t+1}]]
    - Smoothing gain: G_t = P_t A_{t+1}^T P_tilde_{t+1}^{-1}
    - Smoothed mean: m_hat_t = m_t + G_t (m_hat_{t+1} - m_tilde_{t+1})
    - Smoothed cov: P_hat_t = P_t + G_t (P_hat_{t+1} - P_tilde_{t+1}) G_t^T

### Implementation approach
Can be done without macro changes, like the iterated Kalman filter example.
Run the forward pass (filtering) in a Julia loop, store the filter outputs
IBF_t at each step, then run the backward smoothing pass in a second loop.
Each smoothing step is itself a small markov program involving f_{t+1} and
the stored filter output.

### Status
Not started. This is the most "ready to go" idea -- minimal new infrastructure.


## 2. Projection/Approximation Abstraction for Nonlinear Filtering

Rework `src/categories/riemannian-ukf.jl` to use a "project to Gauss" pattern
instead of being a standalone category instance.

### Core idea
Factor the UKF (and EKF, CKF, etc.) into:
1. A nonlinear propagation step (sigma points, function evaluation, etc.)
2. A projection step that maps the result back into the Gaussian family

This way the Gaussian backend (`gauss.jl`) does all the actual Markov category
algebra (compose, otimes, cond), and the nonlinear part is just a way to
compute the parameters of a GaussianKernel from a nonlinear function.

### What this looks like
Instead of `RiemannianUKFKernel` implementing all of `ThMarkovCategoryWithConditionals`
separately, you'd have something like:
- A `project_to_gauss(f_nonlinear, prior_gauss) -> GaussianKernel` function
- The user writes nonlinear dynamics, the system automatically:
  1. Propagates sigma points through the nonlinear function
  2. Recovers mean and covariance of the output
  3. Constructs a GaussianKernel with those parameters
  4. Continues with standard Gaussian algebra for conditioning, etc.

### Why this matters for code reuse
- Compose, otimes, braid, mcopy, delete, cond -- all reused from gauss.jl
- Different approximation methods (UKF, EKF, CKF) differ only in step 1-3
- The Riemannian manifold stuff becomes a detail of the projection, not of the
  whole category

### Open questions
- Where does the projection happen in the pipeline? At compose time? As a
  separate pass? As a functor between categories?
- The claude.ai conversation discussed this as a "projection functor" -- a
  functor from some nonlinear category to Gauss that approximates.
- How to handle the cross-covariance (needed for conditioning/Kalman gain)?
  Currently computed inside the UT but needed by cond().


## 3. Gaussian Random Variable Algebra

Add macros/methods to build GaussianKernels from algebraic equations on
random variables, rather than manually specifying (A, b, Sigma).

### Example: Addition of independent variables
Writing `z = x + y` where x ~ p(x), y ~ q(y) would automatically construct:
```
(p(x) otimes q(y)) . N([I, I], 0, 0)
```
i.e., the kernel that takes independent inputs and sums them.

### Example: Affine dynamics
Writing `f(x) = A*x + B*u + w` where w ~ N(0, Q) would construct:
```
GaussianKernel(A, B*u, Q)
```
recognizing that:
- A*x contributes to the linear map
- B*u is a deterministic bias -> goes into the mean
- w is noise -> its covariance goes into the kernel covariance

### Design questions
- Is this a macro layer (`@kernel f(x) = A*x + B*u + w`) or a runtime algebra?
- How to distinguish random variables (x, w) from deterministic parameters (A, B, u)?
- Could use Julia's type system: if `w` is declared as a GaussianKernel (state),
  its mean/covariance get absorbed. If `u` is a plain vector, it's deterministic.
- Connection to idea #2: this algebra layer would make it much easier to specify
  the "projection" inputs for nonlinear filtering.

### Relationship to existing code
Currently users manually write `GaussianKernel(F, control_bias, Q)` as in
`examples/iterated-kalman-filter.jl:44`. An algebra layer would let them write
the dynamics equation directly.


## 4. Macro Iteration/Recursion Support

Currently, iteration over time steps is done outside the macro (see
`examples/iterated-kalman-filter.jl`). The macro block describes a single
filtering step; a Julia `for` loop feeds posteriors back as priors.

### The idea
Add syntax inside the macro to express time-indexed operations, e.g.:
```julia
@markov begin
    for k in 1:N
        prior[k](x[k]) = sum(x[k-1])( f[k](x[k]|x[k-1]) * posterior[k-1](x[k-1]) )
        joint[k](x[k], y[k]) = g[k](y[k]|x[k]) * prior[k](x[k])
        bayes[k](x[k] | y[k]) = joint[k](x[k], y[k]) / sum(x[k])( joint[k](x[k], y[k]) )
        posterior[k](x[k]) = sum(y[k])( bayes[k](x[k] | y[k]) * meas[k](y[k]) )
    end
end
```

### Compiler design considerations
This is fundamentally a compiler/IR design problem:
- **Loop unrolling**: Simplest approach. Expand the loop at macro-expansion time
  into N copies of the body with indices substituted. Environment grows linearly
  but bounded. Analogous to template metaprogramming.
- **Symbolic indexing**: Keep the loop symbolic in the IR. The wiring diagram has
  a "repeated block" structure. Harder to implement but more powerful -- could
  enable infinite-horizon or variable-length sequences.
- **Fixed-point / recursion**: Express the filter as a recursive equation rather
  than a loop. `posterior[k] = F(posterior[k-1], meas[k])` where F is the
  filtering step. This is closest to the paper's recursive formulations.
- **IR considerations**: Different IRs support different optimizations. The
  current pipeline (Expr -> ParsedExpr -> WiringDiagram -> HomExpr) would need
  extension. A loop node in ParsedExpr? A repeated-block structure in the
  wiring diagram?
- **Environment explosion**: With indexing, the environment potentially has
  entries for every time step. Need to decide: does `posterior[k]` create a
  fresh environment entry per k, or is there a single parameterized entry?

### Risk level
High. This is the most ambitious idea and requires careful design of the
compilation pipeline. Probably should be deferred until the other pieces are
more mature.

### Pragmatic alternative
Keep iteration outside the macro but add convenience functions:
```julia
function run_filter(steps, f, g, prior, measurements)
    for k in 1:steps
        results = @markov begin ... end
        prior = results.posterior
    end
end
```
This is essentially what `iterated-kalman-filter.jl` already does. Could be
packaged as a library function without touching the compiler.


## 5. Square-Root / Information Form Representations

The Gaussian backend currently uses covariance form (A, b, Sigma). Other
numerically important representations exist:
- **Information form**: Store information matrix J = Sigma^{-1} and information
  vector h = J * mu. Conditioning becomes additive (cheap), prediction requires
  inversion (expensive). Used in information filters and SRIF.
- **Square-root covariance**: Store S where Sigma = S * S^T. Better numerical
  stability, avoids forming full covariance.
- **Square-root information**: Store R where J = R^T * R. Combines benefits of
  information form and square-root stability. Used in SRIF (Square-Root
  Information Filter).

### Key insight
All these representations compute the *same Markov category* (Gauss). The
morphisms are identical mathematically. The difference is purely numerical:
- Conditioning is cheap in information form (additive)
- Prediction is cheap in covariance form (affine transform)
- Square-root variants improve numerical conditioning
- The RTS smoother (idea #1) benefits from square-root form

### Implementation approaches

**Option A: Separate category instance** (not recommended)
New types `SRIFStateSpace` / `SRIFKernel` implementing
`ThMarkovCategoryWithConditionals` independently. Duplicates all categorical
structure for what's really a numerical concern. Goes against the code-reuse
philosophy.

**Option B: Parameterize GaussianKernel by representation** (recommended)
The kernel carries a representation trait that selects how the linear algebra
is performed internally. Something like:
```
abstract type GaussianRepresentation end
struct CovarianceForm <: GaussianRepresentation end
struct InformationForm <: GaussianRepresentation end
struct SqrtCovarianceForm <: GaussianRepresentation end
struct SqrtInformationForm <: GaussianRepresentation end

struct GaussianKernel{R <: GaussianRepresentation}
    ...
end
```
The Markov category instance dispatches on the representation for the actual
matrix operations. Conversion between representations is explicit
(`to_information_form(k)`, etc).

Advantages:
- Same categorical interface, different numerics
- Can mix representations if needed (convert at boundaries)
- Naturally extends to the projection abstraction (idea #2) — different
  approximation methods might prefer different representations

**Option C: Compiler optimization pass** (future)
Keep covariance form as the semantic representation. Add a post-evaluation
optimization pass that rewrites the linear algebra to use more efficient
forms. More like a compiler backend optimization. Harder to implement but
transparent to the user.

### Relationship to other ideas
- Fixed-interval smoothing (idea #1): The RTS smoother backward pass involves
  computing P_t * A_{t+1}^T * P_tilde_{t+1}^{-1}. In square-root form, this
  becomes a triangular solve instead of explicit inversion.
- Projection abstraction (idea #2): The choice of representation affects how
  projection is done. Information form makes the update step trivial after
  projection.
- Gaussian algebra (idea #3): The algebra layer should be representation-
  agnostic — it constructs kernels, and the representation is chosen at
  instantiation time.


## Priority Ordering (suggested)

1. **Fixed-interval smoothing** -- Most direct, validates existing infrastructure,
   implements paper's Section 4, no new compiler work needed.
2. **Gaussian algebra layer** -- Medium difficulty, high usability payoff, enables
   idea #3.
3. **Square-root / information form** -- Natural follow-up to smoothing. Option B
   (parameterized representation) is the right approach. Improves numerics
   without duplicating categorical structure.
4. **Projection/approximation abstraction** -- Deep architectural win for code
   reuse, needs Gaussian algebra to be pleasant to use.
5. **Macro iteration** -- Most complex, defer until other pieces mature. Keep
   using external loops for now.
