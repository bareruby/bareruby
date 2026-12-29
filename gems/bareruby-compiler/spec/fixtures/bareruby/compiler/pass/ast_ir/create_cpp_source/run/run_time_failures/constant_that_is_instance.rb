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
class NameError < StandardError
end
class RuntimeError < StandardError
end
class Pin
  def number = 3
end
def read
  PIN.number
rescue NameError
  5
end
show(read)
PIN = Pin.new
show(read)
