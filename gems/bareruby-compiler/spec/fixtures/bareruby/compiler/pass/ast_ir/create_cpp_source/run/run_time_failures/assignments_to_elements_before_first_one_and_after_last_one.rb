class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Exception
end
class StandardError < Exception
end
class IndexError < StandardError
end
class RangeError < StandardError
end
class TypeError < StandardError
end
class Array
  def [](index) = Primitive.array_element(index)
  def []=(index, value)
    Primitive.array_store(index, value)
  end
  def first=(value)
    Primitive.array_store(0, stepped(value))
  end
  def stepped(value)
    show(value)
    value
  end
end
def stored(array, index)
  array[index] = 9
  array[index] || 0
rescue IndexError
  5
rescue RangeError
  6
end
a = [1, 2]
show(stored(a, 1))
a[-2] = 8
show(a[0] || 0)
show(stored(a, -3))
show(stored(a, 2))
show(a[0] || 0)
a.first = 7
show(a[0] || 0)
