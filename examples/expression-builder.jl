### A Pluto.jl notebook ###
# v1.1.0

using Markdown
using InteractiveUtils

# ╔═╡ 8a26f2e8-5100-44f2-89bd-ab02f937dac8
begin
	import Pkg
	Pkg.activate("..")
	using MarkovCats
	using MarkovCats: parse_expr, MarkovEnv, WiringDiagram, to_homexpr_env, normalize_diagram, lower
	using Catlab.WiringDiagrams, Catlab.Graphics
	using Catlab
	using Catlab.Graphics: Graphviz
	import Convex, SCS
	using MarkovCats:SymbolicGaussStateSpace, SymbolicGaussianKernel, auto_generators
	using MarkovCats:sym_state, SymName
	using MarkovCats:evaluate_markov_expr
end

# ╔═╡ 61a2c1f6-d614-4a8f-81ed-8b228b8a6111
md"""
# ExpressionBuilder

Hello! Welcome to ExpressionBuilder. Write MarkovCats.jl expressions, and see how they transform down the pipeline!

Expressions here follow the syntax of discrete probability.

For example, the expression `p(x)` (pronounced "pea of ex") means the probability that the variable `x` takes on certain values.
The expression `f(y|x)` (pronounced "eff of why given ex) is the probability of the variable `y` given a known variable `x`.

## Example Expressions

Try typing the following, and then press Shift+Enter!

* `p(x)`
* `p(x,y)`
* `p(x,y|a)`
* `f(y|x) * p(x)`
* `sum(x)( f(y|x) * p(x) )`

and any combination of sums and products.
"""

# ╔═╡ 305282b6-fa69-47c9-8d3d-691452a091fd
# expr = :(            ↓ TYPE HERE!!!!! ↓               );
expr   = :( sum(x)( f(y|x) * p(x) ) * g(a,b| z,y) );

# ╔═╡ 94d14bf4-df57-4ddf-a0d4-e944ba05253f
wd = expr |> parse_expr |> lower |> first |> normalize_diagram ;

# ╔═╡ f8c42e1f-1112-40ce-a91f-fd889e7f132c


# ╔═╡ e14a258e-e50d-441a-89e4-b30feec5ea8f
wiring_diagram = wd |> ( d -> to_composejl(FreeCartesianCategory, d))

# ╔═╡ 2fa85939-fc79-444f-b34d-2ff6ff7b1ae6
hom_expr = wd |> (d -> to_hom_expr(FreeMarkovCategory, d) )

# ╔═╡ 1925e4d8-70e6-4827-9642-d91a4cc5b882
(hom_generators, ob_generators) = auto_generators(expr);

# ╔═╡ 77626068-6668-4b35-a137-cd2ed161a4a6
gauss_expr = evaluate_markov_expr(SymbolicGaussStateSpace, SymbolicGaussianKernel, hom_expr, hom_generators, ob_generators )

# ╔═╡ a4a0e5af-e1b0-473c-9520-0a8edb5d771d
md"""
## Wiring Diagrams

The first stage of the pipeline above is the *wiring diagram* for your expression.
It represents "information flow". I parse the AST above to generate this. I wish I had time to label the wires with the variable names, but I didn't! You'll have to imagine them.
"""

# ╔═╡ 7972a3c7-8465-464f-a6b1-81d3b1fde0b4
md"""
## Hom Expressions
The expression below that is called a *hom expression*: it's an algebraic expression that represents the same thing as the wiring diagram above. Here's a table of symbols and their meaning:

- A dot means serial composition
- ⊗ means parallel composition
- Δ occurs whenever a wire splits
- ◊ occurs whenever a variable is summed over
- id represents a bare wire
- σ occurs when wires cross

Everything to the right of the `:` is the signature of the expression. Can you follow the hom expression from the diagram above?
"""

# ╔═╡ 81739423-51d9-4854-91be-a4dabaa875b3
md"""
## Gauss: The Computational Target

The hom expression then gets mapped to computation for Gaussian normal distributions, as shown above. These have linear transformation matrrices, mean vectors, and covariance matrices. The user will supply one of each to every term in their expression, and then my library will pipe them all together! 

Note: If your expression is even mildly complicated, then the Gaussian expression will explode. Too big though, and it just won't render. Try to find the limit, it's fun
"""

# ╔═╡ b3122bc0-4d75-4e82-8a9b-7b96299848ad
# ╠═╡ disabled = true
#=╠═╡
bexpr = :(begin
	prior(xbar) = ∑(xhat)(f(xbar|xhat)*initial(xhat))
	joint(xbar, z) = g(z|xbar) * prior(xbar)
end);
  ╠═╡ =#

# ╔═╡ 2add26a0-a09d-4431-882d-73fceefb0116
# ╠═╡ disabled = true
#=╠═╡
wdenv = bexpr |> parse_expr |> MarkovEnv{WiringDiagram};
  ╠═╡ =#

# ╔═╡ f93b3393-b7fe-4165-88ed-5527c8a3307e
# ╠═╡ disabled = true
#=╠═╡
 map(collect(wdenv.dict)) do (name, entry)
    entry.morphism |> normalize_diagram |> (d -> to_graphviz(d, orientation=LeftToRight));
 end
  ╠═╡ =#

# ╔═╡ Cell order:
# ╟─8a26f2e8-5100-44f2-89bd-ab02f937dac8
# ╟─61a2c1f6-d614-4a8f-81ed-8b228b8a6111
# ╠═305282b6-fa69-47c9-8d3d-691452a091fd
# ╟─94d14bf4-df57-4ddf-a0d4-e944ba05253f
# ╟─f8c42e1f-1112-40ce-a91f-fd889e7f132c
# ╟─e14a258e-e50d-441a-89e4-b30feec5ea8f
# ╟─2fa85939-fc79-444f-b34d-2ff6ff7b1ae6
# ╟─1925e4d8-70e6-4827-9642-d91a4cc5b882
# ╟─77626068-6668-4b35-a137-cd2ed161a4a6
# ╟─a4a0e5af-e1b0-473c-9520-0a8edb5d771d
# ╟─7972a3c7-8465-464f-a6b1-81d3b1fde0b4
# ╟─81739423-51d9-4854-91be-a4dabaa875b3
# ╟─b3122bc0-4d75-4e82-8a9b-7b96299848ad
# ╟─2add26a0-a09d-4431-882d-73fceefb0116
# ╟─f93b3393-b7fe-4165-88ed-5527c8a3307e
