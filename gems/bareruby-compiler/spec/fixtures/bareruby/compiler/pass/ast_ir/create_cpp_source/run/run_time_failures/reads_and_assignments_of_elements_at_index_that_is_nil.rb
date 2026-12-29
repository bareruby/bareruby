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
def read(array, index)
  array[index] || 0
rescue TypeError
  5
end
def stored(array, index)
  array[index] = 3
  array[1] || 0
rescue TypeError
  6
end
def flagged(array, index)
  array[index] ? 1 : 0
rescue TypeError
  5
end
a = [1, 2]
b = [true, false]
show(read(a, true ? 1 : nil))
show(read(a, false ? 1 : nil))
show(stored(a, true ? 1 : nil))
show(stored(a, false ? 1 : nil))
show(flagged(b, true ? 0 : nil))
show(flagged(b, true ? 1 : nil))
show(flagged(b, false ? 1 : nil))
