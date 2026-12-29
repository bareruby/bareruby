class BasicObject
  def initialize = nil
end
class Object < BasicObject
  def raise(...) = Primitive.raise_exception(...)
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
class Exception
  attr_reader :message
  def initialize(message = nil) = @message = message
end
class StandardError < Exception
end
class RuntimeError < StandardError
end
class NameError < StandardError
end
class NoMethodError < NameError
end
class Node
  attr_accessor :value, :rest
  def initialize(value, rest)
    @value = value
    @rest = rest
  end
end
class Holder
  attr_accessor :list, :name
end
# The calls take the places that the earlier calls left.
def overwrite(n)
  return nil if n == 0
  Node.new("w#{n - 1}", overwrite(n - 1))
end
def show_list(node)
  while node
    show(node.value)
    node = node.rest
  end
end
def set(holder, n)
  holder.name = "f#{n}"
  raise("x")
end
holder = Holder.new
begin
  set(holder, 3)
rescue RuntimeError
  overwrite(9)
end
show(holder.name || "")
