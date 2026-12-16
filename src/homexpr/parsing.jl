function normalize_diagram(diagram::WiringDiagram)
    cart_exp = to_hom_expr(FreeCartesianCategory, diagram)
    normalized_diagram = to_wiring_diagram(cart_exp)
    return normalized_diagram
end

function to_markov_expr(diagram::WiringDiagram)
    normalized_diagram = normalize_diagram(diagram)
    return to_hom_expr(FreeMarkovCategory, normalized_diagram)
end

function obj_from_syms(vars::Vector{Symbol})
    if isempty(vars)
        munit(FreeMarkovCategory.Ob)
    else
        otimes((x -> FreeMarkovCategory.Ob{:generator}([x],[])).(vars))
    end
end

# TODO: Make this less ugly?
to_homexpr_entry(entry::KernelEntry{WiringDiagram}) = KernelEntry{FreeMarkovCategory.Hom}(to_markov_expr(entry.morphism))

function to_homexpr_entry(entry::CondEntry{WiringDiagram})
    boundary = to_markov_expr(entry.boundary)
    innards = to_markov_expr(entry.innards)
    cond_vars = entry.cond_vars
    input_vars = entry.input_vars
    output_vars = entry.output_vars
    return CondEntry{FreeMarkovCategory.Hom}(boundary,
                                             innards,
                                             input_vars,
                                             output_vars,
                                             cond_vars)
end

function to_homexpr_env(env::MarkovEnv{WiringDiagram})
    new_env_dict = Dict{Symbol, EnvEntry{FreeMarkovCategory.Hom}}()
    for (k,v) in env.dict
        new_env_dict[k] = to_homexpr_entry(v)
    end
    return MarkovEnv{FreeMarkovCategory.Hom}(new_env_dict)
end

function wrap_cond(entry::CondEntry{FreeMarkovCategory.Hom})
    input_obj = obj_from_syms(entry.input_vars)
    output_obj = obj_from_syms(entry.output_vars)
    cond_obj = obj_from_syms(entry.cond_vars)
    morphism = entry.innards
    cond(input_obj, output_obj, cond_obj, morphism)
end

function substitute_cond(exp::FreeMarkovCategory.Hom, condexp::FreeMarkovCategory.Hom, name::Symbol)
    ObType = FreeMarkovCategory.Ob
    HomType = FreeMarkovCategory.Hom
    f = e -> (nameof(e) == name) ? condexp : e
    terms = Dict(:Hom => f)
    functor((ObType, HomType), exp; terms=terms)
end

"""
Support function for conditinal_dependency_graph()
"""
function leafnames(exp::FreeMarkovCategory.Hom)::Vector{Symbol}
    if head(exp) == :generator
        return [nameof(exp)]
    else
        branches = filter(e -> e isa FreeMarkovCategory.Hom, args(exp))
        return vcat([leafnames(b) for b in branches]...)
    end
end

contains(entry::KernelEntry, name::Symbol) = name in leafnames(entry.morphism)
contains(entry::CondEntry, name::Symbol) = name in leafnames(entry.innards)

"""
This builds a dependency graph for conditional expressions.
As constructed, homexpr envs contain basic entries with a hom expr,
and also conditional entries with two homexprs: one representing the 
inner wiring diagram, and one representing the boundary box.
Since WiringDiagrams do not support bending wires back, diagrams with
conditionals will just contain the boundary box, which parses to a
generator term in the homexpr. This builds the dependency graph of
homexprs that have conditionals in them, so that the the boundary
generator terms can be replaced with cond(interior homexpr) terms.

The structure of the graph is as follows:
expr1 => expr2 means that expr1 is the interior to a conditional
contained in expr2.
Necessarily, expr1 is a conditional entry in the env.
expr2 can be a primitive entry, or a conditional entry
in the case of nested conditionals.

The symbols in the DependencyGraph{Symbol} are the names of the entries 
in the env.
"""
function conditional_dependency_graph(env::MarkovEnv{FreeMarkovCategory.Hom})::DependencyGraph{Symbol}
    nodes = [k for (k,v) in env.dict]
    conditionals = filter(k -> env[k] isa CondEntry, nodes)
    dependencies(node) = filter(cond -> contains(env[node], cond), conditionals)
    dependency_pairs(node) = [dep => node for dep in dependencies(node)]
    edges = vcat([dependency_pairs(node) for node in nodes]...)
    return DependencyGraph(nodes, edges)
end

"""
This function returns a new env with all conditional entries removed, and all primitive
entries containing a conditional generator substituted with a cond() expr
"""
function splice_conds(env::MarkovEnv{FreeMarkovCategory.Hom})::MarkovEnv{FreeMarkovCategory.Hom}
    dep_graph = conditional_dependency_graph(env)
    sorted_names = topological_sort(dep_graph)
    conds = filter(n -> env[n] isa CondEntry, sorted_names)

    # Create copy of env
    new_env = MarkovEnv{FreeMarkovCategory.Hom}(Dict(env.dict))
    for cond in conds
        pairs = filter(p -> first(p) == cond, dep_graph.edges)
        targets = last.(pairs)

        for target in targets
            wrapped_condexp = wrap_cond(new_env[cond])
            if new_env[target] isa KernelEntry
                new_exp = substitute_cond(new_env[target].morphism, wrapped_condexp, cond)
                new_env.dict[target] = KernelEntry{FreeMarkovCategory.Hom}(new_exp)
            else
                new_exp = substitute_cond(new_env[target].innards, wrapped_condexp, cond)

                new_entry = CondEntry{FreeMarkovCategory.Hom}(
                                                              new_env[target].boundary,
                                                              new_exp,
                                                              new_env[target].input_vars,
                                                              new_env[target].output_vars,
                                                              new_env[target].cond_vars)
                new_env.dict[target] = new_entry
            end
        end

        delete!(new_env.dict, cond)
    end
    return new_env
end
