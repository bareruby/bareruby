class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { symbol: Symbol }
  Primitive.native_def :picked, function: :picked, returns: Symbol, parameters: { symbol: Symbol }
end
def pick(first) = first ? :ready : :"\"a\\\n\0001é"
kept = :ready
show(kept)
show(pick(true))
show(pick(false))
show(picked(:[]=))
