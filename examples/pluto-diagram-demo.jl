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
end

# ╔═╡ 305282b6-fa69-47c9-8d3d-691452a091fd
###    :( TYPE HERE!!!!!                               )###
expr = :( ∑(x)(f(y|x)*p(x)));

# ╔═╡ 94d14bf4-df57-4ddf-a0d4-e944ba05253f
wd = expr |> parse_expr |> lower |> first |> normalize_diagram ;

# ╔═╡ e14a258e-e50d-441a-89e4-b30feec5ea8f
wd |> ( d -> to_composejl(FreeCartesianCategory, d))

# ╔═╡ 2fa85939-fc79-444f-b34d-2ff6ff7b1ae6
hex = wd |> to_hom_expr

# ╔═╡ b3122bc0-4d75-4e82-8a9b-7b96299848ad
bexpr = :(begin
	prior(xbar) = ∑(xhat)(f(xbar|xhat)*initial(xhat))
	joint(xbar, z) = g(z|xbar) * prior(xbar)
end);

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
# ╠═305282b6-fa69-47c9-8d3d-691452a091fd
# ╠═94d14bf4-df57-4ddf-a0d4-e944ba05253f
# ╠═e14a258e-e50d-441a-89e4-b30feec5ea8f
# ╠═2fa85939-fc79-444f-b34d-2ff6ff7b1ae6
# ╟─b3122bc0-4d75-4e82-8a9b-7b96299848ad
# ╠═2add26a0-a09d-4431-882d-73fceefb0116
# ╠═f93b3393-b7fe-4165-88ed-5527c8a3307e
