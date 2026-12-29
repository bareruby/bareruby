class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
end
class Exception
end
class StandardError < Exception
end
class ArgumentError < StandardError
end
class String
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class NilClass
  def to_s = "none"
end
class Pin
  def to_s(base) = "pin"
end
def pin(given)
  value = (Pin.new if given)
  show("#{value}")
rescue ArgumentError
  show("no text")
end
pin(false)
pin(true)
