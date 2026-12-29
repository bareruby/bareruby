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
  def add(value, other = Pin.said(9))
    yield(value)
  end
  def self.said(value)
    Object.new.said(value)
  end
  def nothing(value)
  end
end
class Object
  def said(value)
    show(value)
    value
  end
end
def pin(a) = a ? Pin.new : nil
def added(a)
  pin(a).add(said(2)) { |value| value ? 4 : 5 }
rescue NoMethodError
  5
end
def empty(a)
  pin(a).nothing(said(2)) { |value| value }
  1
rescue NoMethodError
  5
end
show(added(true))
show(added(false))
show(empty(true))
show(empty(false))
