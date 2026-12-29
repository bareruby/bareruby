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
class Base
  def put(value) = @@level = value
end
class Pin < Base
  def level = @@level
  def write(value) = @@level = value
  def fill = @@level ||= 4
end
def said(value)
  show(value)
  value
end
def read
  Pin.new.level
rescue RuntimeError
  5
end
def written(value)
  Pin.new.write(said(value))
rescue RuntimeError
  6
end
def filled
  Pin.new.fill
rescue RuntimeError
  7
end
show(written(1))
Base.new.put(2)
show(2)
show(read)
show(written(3))
show(filled)
