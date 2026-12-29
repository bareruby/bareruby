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
class Class
  def new(...) = Primitive.new_instance(...)
end
class Array
  def [](index) = Primitive.array_element(index)
end
class Range
  def begin = @begin
end
class ListError < StandardError
  def initialize(list, range)
    @list = list
    @range = range
  end
  def second = @list[1] || 0
  def start = @range.begin
end
def failed(value) = Primitive.raise_exception(ListError.new([4, value], value..6))
def second
  failed(5)
rescue ListError => e
  e.second
end
def start
  failed(3)
rescue ListError => e
  e.start
end
show(second)
show(start)
