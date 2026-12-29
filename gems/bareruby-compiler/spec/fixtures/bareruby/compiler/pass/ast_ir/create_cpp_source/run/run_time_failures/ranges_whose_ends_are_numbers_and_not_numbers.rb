class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :number, function: :number, returns: Float, parameters: { kind: Int }
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Exception
end
class StandardError < Exception
end
class ArgumentError < StandardError
end
class Range
  def begin = @begin
  def end = @end
end
def both(a, b)
  c = a..b
  1
rescue ArgumentError
  5
end
def optional(a, b)
  c = a...b
  1
rescue ArgumentError
  5
end
def begun(a, b)
  c = a...b
  1
rescue ArgumentError
  5
end
show(both(number(1), number(2)))
show(both(number(0), number(2)))
show(both(number(2), number(0)))
show(both(1, number(0)))
c = 1.5..2.5
d = number(0)..
show(2)
show(optional(number(0), true ? 1 : nil))
show(optional(number(0), false ? 1 : nil))
show(begun(true ? number(1) : nil, 2))
show(begun(true ? number(0) : nil, 2))
show(begun(false ? number(0) : nil, 2))
