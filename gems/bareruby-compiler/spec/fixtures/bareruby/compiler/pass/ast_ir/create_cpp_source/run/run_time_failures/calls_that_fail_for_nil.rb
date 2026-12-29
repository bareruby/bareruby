class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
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
class Integer
  def twice(value) = 1
  def one = 1
  def size = 1
end
class NilClass
  def one(value) = 2
end
def maybe(a) = a ? 3 : nil
def said(value)
  show(value)
  value
end
def receiver(a)
  maybe(a).twice(said(2))
rescue NoMethodError
  5
end
def argument(a)
  show(maybe(a))
  6
rescue TypeError
  7
end
def number(a)
  maybe(a).one
rescue ArgumentError
  7
end
show(receiver(true))
show(receiver(false))
show(argument(true))
show(argument(false))
show(number(true))
show(number(false))
