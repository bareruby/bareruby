class BasicObject
  def initialize = nil
end
class Object < BasicObject
end
class Array
  def []=(index, value)
    Primitive.array_store(index, value)
  end
end
class Exception
end
class StandardError < Exception
end
class IndexError < StandardError
end
class RangeError < StandardError
end
a = [1]
begin
  a[0] = 2
rescue => e
  e; nil
end
