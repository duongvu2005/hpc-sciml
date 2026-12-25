# A small neural network learns XOR: deep learning as function approximation.
using Flux, Random, Plots

xor_labels(x) = [xor(a > 0.5f0, b > 0.5f0) for (a, b) in eachcol(x)]

function make_data(n; classes=[true, false])
    x = rand(Float32, 2, n)
    y = xor_labels(x)
    return x, y, Matrix{Float32}(Flux.onehotbatch(y, classes))
end

function train!(model, x, y_onehot; epochs=100, lr=0.01f0)
    loader = Flux.DataLoader((x, y_onehot); batchsize=64, shuffle=true)
    loss(m, x, y) = Flux.logitcrossentropy(m(x), y)
    opt_state = Flux.setup(Adam(lr), model)
    for _ in 1:epochs
        Flux.train!(loss, model, loader, opt_state)
    end
    return model
end

prob_true(model, x) = softmax(model(x); dims=1)[1, :]

function plot_results(x, y, prob_before, prob_after)
    x1, x2 = x[1, :], x[2, :]
    panel(z, title) = scatter(x1, x2; marker_z=z, title, clims=(0, 1), legend=false)
    return plot(panel(y, "True classification"),
                panel(prob_before, "Untrained network"),
                panel(prob_after, "Trained network");
                layout=(1, 3), size=(1000, 330))
end

function main()
    Random.seed!(67)
    classes = [true, false]
    x_train, _, y_train = make_data(1024; classes)
    x_test, y_test, _ = make_data(256; classes)

    model = Chain(Dense(2 => 8, tanh), Dense(8 => 2))
    prob_before = prob_true(model, x_test)
    train!(model, x_train, y_train)
    prob_after = prob_true(model, x_test)

    predictions = Flux.onecold(model(x_test), classes)
    println("test accuracy: ", sum(predictions .== y_test) / length(y_test))

    savefig(plot_results(x_test, y_test, prob_before, prob_after),
            joinpath(@__DIR__, "nn-approximates-xor.png"))
end

if abspath(PROGRAM_FILE) == @__FILE__
    main()
end
