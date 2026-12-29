class BasicObject
end
class Object < BasicObject
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Array
  def length = Primitive.array_length
end
class Range
  attr_reader :end
end
class Strip
  def initialize = store
  def store
    @levels = [1, 2]
    @limits = 0..9
    nil
  end
  def size = @levels.length
  def last = @limits.end
end
strip = Strip.new
a = strip.size
b = strip.last
