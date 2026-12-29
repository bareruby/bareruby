class BasicObject
  def initialize = nil
end
class Object < BasicObject
end
class NilClass
  def to_s = nil
  def add(other) = other
end
class Integer
  Primitive.native_def :add, function: :add, returns: Int, parameters: { self: Int, other: Int }
  def bar = 1
  def to_s(base) = base
  def bad = 2
end
class Exception
end
class StandardError < Exception
end
class NameError < StandardError
end
class NoMethodError < NameError
end
class ArgumentError < StandardError
end
class TypeError < StandardError
end
c = true
y = c ? 1 : nil
begin
  y.bar
  y.to_s(2)
  y.add(1.5)
rescue => e
  e; nil
end
begin
  y&.bad(1)
rescue => e
  e; nil
end
begin
  1.zap
  y.zap
rescue => e
  e; nil
end
