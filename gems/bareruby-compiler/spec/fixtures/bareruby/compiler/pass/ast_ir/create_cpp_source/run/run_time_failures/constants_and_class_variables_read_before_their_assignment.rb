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
  def level = @@level
  def level=(value)
    @@level = value
  end
  def replace = @@level &&= 4
end
def constant
  LIMIT
rescue NameError
  5
end
def variable
  Pin.new.level
rescue NameError
  6
end
def replaced
  Pin.new.replace
rescue NameError
  7
end
show(constant)
show(variable)
show(replaced)
LIMIT = 2
Pin.new.level = 3
show(constant)
show(variable)
show(replaced)
