class BasicObject
end
class Object < BasicObject
end
class A
  class << self
    Primitive.native_def :add, function: :add_int, returns: Int, parameters: { other: Int }
    Primitive.native_def :add, function: :add_nil, returns: nil, parameters: { other: nil }
  end
end
class B < A
  def self.add(other) = super
end
t = true
a = (t ? 1 : nil)
r = B.add(a)
