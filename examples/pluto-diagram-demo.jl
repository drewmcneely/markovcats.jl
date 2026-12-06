### A Pluto.jl notebook ###
# v1.1.0

using Markdown
using InteractiveUtils

# ╔═╡ 8a26f2e8-5100-44f2-89bd-ab02f937dac8
begin
	import Pkg
	Pkg.activate("..")
	using MarkovCats
	using MarkovCats: parse_expr, MarkovEnv, WiringDiagram, to_homexpr_env, normalize_diagram
	using Catlab.WiringDiagrams, Catlab.Graphics
	using Catlab.Graphics: Graphviz
end

# ╔═╡ b3122bc0-4d75-4e82-8a9b-7b96299848ad
expr = :(begin
	prior(xbar) = ∑(xhat)(f(xbar|xhat)*initial(xhat))
	joint(xbar, z) = g(z|xbar) * prior(xbar)
end)

# ╔═╡ 2add26a0-a09d-4431-882d-73fceefb0116
wdenv = expr |> parse_expr |> MarkovEnv{WiringDiagram}

# ╔═╡ f93b3393-b7fe-4165-88ed-5527c8a3307e
 map(collect(wdenv.dict)) do (name, entry)
    entry.morphism |> normalize_diagram |> (d -> to_graphviz(d, orientation=LeftToRight))
 end

# ╔═╡ Cell order:
# ╟─8a26f2e8-5100-44f2-89bd-ab02f937dac8
# ╠═b3122bc0-4d75-4e82-8a9b-7b96299848ad
# ╟─2add26a0-a09d-4431-882d-73fceefb0116
# ╟─f93b3393-b7fe-4165-88ed-5527c8a3307e
