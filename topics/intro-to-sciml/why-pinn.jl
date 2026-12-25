# Why physics-informed? Learning a spring's force law from very little data.
# True system (mass m = 1): x'' = F(x) with F(x) = -kx + 0.1 sin(x).
# We only measure the force at 4 times. A plain NN fits those 4 points but
# not the force law; adding Hooke's law F(x) ≈ -kx as a soft penalty (a PINN-style
# loss term) pulls it toward the right function even though Hooke's law is
# not exactly true here.
using DifferentialEquations, Flux, Plots, Random

function true_spring_force(x, k=1.0)
    return -k*x + 0.1 * sin(x)
end

# solve the true system; return a dense trajectory (for plotting) and a few
# sparse measurements (the "bad dataset")
function generate_bad_dataset(; k=1.0, t_obs=0:3.3:10, t_plot=0:0.01:10)
    problem = SecondOrderODEProblem(
        (dx, x, k, t) -> true_spring_force(x, k),
        1.0, 0.0, (0.0, 10.0), k
    )
    solution = solve(problem)

    # each state is [velocity, position]
    position(t) = solution(t)[2]
    x_plot = position.(t_plot)
    x_obs = position.(t_obs)

    truth = (t=t_plot, x=x_plot, force=true_spring_force.(x_plot, k))
    data = (t=t_obs, x=Float32.(x_obs), force=Float32.(true_spring_force.(x_obs, k)))
    return truth, data
end

make_nn() = Chain(x -> [x], Dense(1 => 32, tanh), Dense(32 => 1), first)

# match the measured forces
data_loss(nn, data) = sum(abs2, nn(x) - F for (x, F) in zip(data.x, data.force))

# physics prior: Hooke's law, F(x) = -kx, checked at many positions (no data needed)
physics_loss(nn, k, xs) = sum(abs2, nn(x) - (-k * x) for x in xs)

function train!(loss, nn; steps=5000, lr=0.01)
    opt = Flux.setup(Adam(lr), nn)
    Flux.train!(loss, nn, Iterators.repeated((), steps), opt)
    return nn
end

function main()
    Random.seed!(1)
    k = 1.0
    truth, data = generate_bad_dataset(; k)

    # plain NN: data only
    nn_plain = train!(nn -> data_loss(nn, data), make_nn())

    # PINN-style: data + λ * physics prior
    λ = 0.1f0
    xs_physics = 2 .* rand(Float32, 100) .- 1   # random positions in [-1, 1]
    nn_pinn = train!(nn -> data_loss(nn, data) + λ * physics_loss(nn, Float32(k), xs_physics), make_nn())

    x_plot32 = Float32.(truth.x)
    for (name, nn) in (("plain NN", nn_plain), ("PINN", nn_pinn))
        err = maximum(abs.(nn.(x_plot32) .- truth.force))
        println(rpad(name, 10), "max force error along the trajectory: ", round(err, sigdigits=3))
    end

    p = plot(truth.t, truth.force; xlabel="t", ylabel="force", label="True Force", linewidth=2)
    plot!(p, truth.t, nn_plain.(x_plot32); label="Plain NN", linestyle=:dash)
    plot!(p, truth.t, nn_pinn.(x_plot32); label="PINN", linestyle=:dash)
    scatter!(p, data.t, data.force; label="Force Measurements")
    savefig(p, joinpath(@__DIR__, "why-pinn.png"))
end

if abspath(PROGRAM_FILE) == @__FILE__
    main()
end
