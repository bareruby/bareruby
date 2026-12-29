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
class NameError < StandardError
end
class NoMethodError < NameError
end
class String
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Integer
  def to_s = "number"
end
class Pin
  def to_s = Primitive.raise_exception(NameError)
end
def step(text)
  show(text)
  text
end
def number(given)
  value = (3 if given)
  show("#{step("a")}#{value}#{step("b")}")
rescue NoMethodError
  show("no number")
end
def pin
  show("#{step("c")}#{Pin.new}#{step("d")}")
rescue NameError
  show("no name")
end
number(true)
number(false)
pin
