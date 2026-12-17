# Resources flattened after the components, in this order
const _DIFF_RESOURCES = (Properties, Expectations, PriceIndices, MacroeconomicState, Epsilons, TimeIndex)

# Structs we look inside: our own types only (not Ark.Entity, FixedSizeWeightVector, ...)
_is_bit_struct(x) = isstructtype(typeof(x)) && Base.moduleroot(parentmodule(typeof(x))) === Base.moduleroot(@__MODULE__)

function _flatten_struct!(v::Vector{<:AbstractFloat}, obj)
    for fname in fieldnames(typeof(obj))
        if fname in (:del, :lastid, :id_to_index, :ID)
            continue
        end

        field = getfield(obj, fname)

        # Append numbers and arrays of numbers, and look inside nested structs
        # (e.g. Properties)
        if isa(field, Number)
            push!(v, FloatType(field))
        elseif isa(field, AbstractVector{<:Number})
            append!(v, FloatType.(field))
        elseif isa(field, AbstractMatrix{<:Number})
            append!(v, FloatType.(vec(field)))
        elseif _is_bit_struct(field)
            _flatten_struct!(v, field)
        end
    end
    return
end

# Components and Properties are immutable, so this returns the updated object
# instead of mutating it. Arrays are still filled in place.
function _unflatten_struct(obj, arr::AbstractVector{<:AbstractFloat}, pos_ref::Ref{Int})
    new_fields = map(fieldnames(typeof(obj))) do fname
        field_val = getfield(obj, fname)
        fname in (:del, :lastid, :id_to_index, :ID) && return field_val
        FieldType = typeof(field_val)
        if FieldType <: Number
            # Extract scalar value
            val = arr[pos_ref[]]
            pos_ref[] += 1
            return FieldType <: Integer ? round(FieldType, Float64(val)) : FieldType(val)
        elseif FieldType <: Union{AbstractVector{<:Number}, AbstractMatrix{<:Number}}
            # Extract slice (works for vectors and matrices)
            len = length(field_val)
            chunk = reshape(@view(arr[pos_ref[]:(pos_ref[] + len - 1)]), size(field_val))
            ElType = eltype(field_val)
            if ElType <: Integer
                field_val .= round.(ElType, Float64.(chunk)) # Broadcast round for integers
            else
                field_val .= ElType.(chunk)                  # Broadcast conversion for floats
            end
            pos_ref[] += len
            return field_val
        elseif _is_bit_struct(field_val)
            return _unflatten_struct(field_val, arr, pos_ref)
        end
        return field_val
    end
    if ismutable(obj)
        for (fname, val) in zip(fieldnames(typeof(obj)), new_fields)
            setfield!(obj, fname, val)
        end
        return obj
    end
    return typeof(obj)(new_fields...)
end

# Every component column of every component type: world._storages[k].data[table]
function _foreach_column(f, world::Ark.World)
    foreach(world._storages) do storage
        for col in storage.data
            col === storage.empty_column && continue  # placeholder for tables without this component
            f(col)
        end
    end
    return
end

function model_to_array(model)
    world = model.world
    v = FloatType[]

    # The order of these loops is critical and must be mirrored in `array_to_model`
    _foreach_column(world) do col
        for c in col
            _flatten_struct!(v, c)
        end
    end
    for R in _DIFF_RESOURCES
        _flatten_struct!(v, Ark.get_resource(world, R))
    end

    return v
end

function array_to_model(arr::AbstractVector, original_model)
    # Create a deep copy to preserve non-state data and structure
    new_model = deepcopy(original_model)
    world = new_model.world
    pos = Ref(1) # Use a Ref so its value can be mutated by the helper function

    # The order MUST be identical to the one in `model_to_array`
    _foreach_column(world) do col
        for i in eachindex(col)
            col[i] = _unflatten_struct(col[i], arr, pos)
        end
    end
    for R in _DIFF_RESOURCES
        Ark.set_resource!(world, _unflatten_struct(Ark.get_resource(world, R), arr, pos))
    end

    return new_model
end
