class BasicObject
end
class Object < BasicObject
  Primitive.native_def :pick, function: :int_int, returns: Int, parameters: { a: Int, b: Bool }
  Primitive.native_def :pick, function: :nil_int, returns: Int, parameters: { a: nil, b: Bool }
  Primitive.native_def :pick, function: :nil_nil, returns: Int, parameters: { a: nil, b: nil }
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
def number(c) = c ? 1 : nil
def flag(c) = c ? false : nil
show(pick(number(true), flag(true)))
show(pick(number(false), flag(true)))
show(pick(number(false), flag(false)))
