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
class NoMethodError < StandardError
end
class TypeError < StandardError
end
class ArgumentError < StandardError
end
class Pin
  attr_writer :level
  def add(value) = value
end
def pin(a) = a ? Pin.new : nil
def said(value)
  show(value)
  value
end
def number(a)
  pin(a)&.add(said(3), 4)
  1
rescue ArgumentError
  5
end
def written(a)
  pin(a).level = said(3)
  2
rescue NoMethodError
  6
end
show(number(false))
show(number(true))
show(written(true))
show(written(false))
