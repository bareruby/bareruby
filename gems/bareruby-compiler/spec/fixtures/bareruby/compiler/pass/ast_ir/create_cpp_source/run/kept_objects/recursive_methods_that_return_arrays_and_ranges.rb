class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Integer
  Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
end
class Array
  def [](index) = Primitive.array_element(index)
end
class Range
  def begin = @begin
  def end = @end
end
class Pair
  attr_reader :numbers, :span
  def initialize(numbers, span)
    @numbers = numbers
    @span = span
  end
end
def pairs(count)
  return [Pair.new([count, 5], count..9), nil] if count == 0
  below = pairs(count - 1)
  [Pair.new([count, 6], (count + 1)...20), below[0]]
end
def span(count) = count == 0 ? (1..3) : span(count - 1)
all = pairs(2)
first = all[0]
second = all[1]
if first
  numbers = first.numbers
  show(numbers[0] + numbers[1])
  ends = first.span
  show(ends.begin + ends.end)
end
if second
  others = second.numbers
  show(others[0] + others[1])
end
last = span(2)
show(last.begin + last.end)
