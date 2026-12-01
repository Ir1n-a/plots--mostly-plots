# gcd_batch.jl — one row per charge/discharge file (Nova export: Time | V | Time | V)
# Usage: set ROOT and I below, then  julia gcd_batch.jl
# Output: gcd_summary.csv next to this script

const ROOT = raw"/Users/irina/Desktop/TiN stability"   # <-- top folder with all iteration subfolders
const I    = 0.5e-3                            # current in A (0.5 mA)

trapz(t, V) = sum((t[i+1] - t[i]) * (V[i+1] + V[i]) / 2 for i in 1:length(t)-1)

function read_gcd(path)
    tc, Vc, td, Vd = Float64[], Float64[], Float64[], Float64[]
    for line in eachline(path)
        p = split(line, '\t')                   # header / blank lines simply fail to parse
        if length(p) >= 2
            a, b = tryparse(Float64, p[1]), tryparse(Float64, p[2])
            (a !== nothing && b !== nothing) && (push!(tc, a); push!(Vc, b))
        end
        if length(p) >= 4
            a, b = tryparse(Float64, p[3]), tryparse(Float64, p[4])
            (a !== nothing && b !== nothing) && (push!(td, a); push!(Vd, b))
        end
    end
    return tc, Vc, td, Vd
end

# number at the end of the filename: "...0.5mA(37).txt" or "..._37_.txt" -> 37 (0 if none)
fileindex(name) = (m = match(r"[\(_](\d+)[\)_]?\.txt$"i, name); m === nothing ? 0 : parse(Int, m[1]))

rows = String[]
push!(rows, "folder,file,index,t_charge_s,t_discharge_s,intV_charge_Vs,intV_discharge_Vs,dV_discharge_V,C_discharge_mF,energy_eff,coulombic_eff,IR_drop_V")

dir_name=[]

for (dir, _, files) in walkdir(ROOT)
    push!(dir_name,basename(dir))
    txts = filter(f -> endswith(lowercase(f), ".txt"), files)
    sort!(txts, by = fileindex)                 # natural order 1,2,…,10 not 1,10,2
    for f in txts
        path = joinpath(dir, f)
        try
            tc, Vc, td, Vd = read_gcd(path)
            (length(tc) < 3 || length(td) < 3) && continue
            iv_c, iv_d = trapz(tc, Vc), trapz(td, Vd)
            dVd  = maximum(Vd) - minimum(Vd)
            Cdis = 2I * iv_d / dVd^2
            push!(rows, join((repr(relpath(dir, ROOT)), repr(f), fileindex(f),
                tc[end]-tc[1], td[end]-td[1], iv_c, iv_d, dVd, Cdis*1e3,
                iv_d/iv_c, (td[end]-td[1])/(tc[end]-tc[1]), Vc[end]-Vd[1]), ","))
        catch e
            @warn "skipped" path e
        end
    end
end

println(dir_name)

out = joinpath(@__DIR__, "gcd_summary.csv")
write(out, join(rows, "\n"))
println("wrote ", length(rows)-1, " cycles to ", out)