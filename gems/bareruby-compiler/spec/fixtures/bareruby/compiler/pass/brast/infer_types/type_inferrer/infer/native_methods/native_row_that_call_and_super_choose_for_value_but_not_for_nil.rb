class BasicObject
  def initialize = nil
end
class Object < BasicObject
end
module Adder
  Primitive.native_def :add, function: :add, returns: Int, parameters: { self: Int, other: Int }
end
class Integer
  include Adder
  Primitive.native_def :plus, function: :plus, returns: Int, parameters: { self: Int, other: Int }
  def add(other) = super(other)
end
class Exception
end
class StandardError < Exception
end
class TypeError < StandardError
end
c = true
y = c ? 1 : nil
begin
  1.plus(y)
rescue => e
  e; nil
end
begin
  1.add(y)
rescue => e
  e; nil
end
