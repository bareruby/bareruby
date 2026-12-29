class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
end
class String
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class NilClass
  def nil? = true
end
class Integer
  Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
  Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
  Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
end
def label(n) = "n#{n}"
def outer(n) = label(n)
a = label(1)
b = outer(2)
show(a)
show(b)
show("#{a}#{b}")
