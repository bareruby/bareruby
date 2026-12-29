class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Exception
end
class StandardError < Exception
end
class Pin
  def number = 8
end
class NoMethodError < StandardError
  def initialize = $last = Pin.new
end
class Integer
  def size = 1
end
def failed(a)
  (a ? 3 : nil).size
rescue NoMethodError
  5
end
show(failed(false))
show(failed(false))
last = $last
show(last ? last.number : 0)
