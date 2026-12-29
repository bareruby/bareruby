class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class String
end
class Integer
  Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
  Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
end
class Exception
end
class StandardError < Exception
end
class TypeError < StandardError
end
class Label
  attr_accessor :text
end
class LabelError < StandardError
  attr_reader :label
  def initialize(label) = @label = label
end
class ReadError < StandardError
  attr_reader :text
  def initialize(text) = @text = text
end
def name(n) = "m#{n}"
def fail(n) = Primitive.raise_exception(ReadError, "read #{n} failed")
def fail_with(label)
  begin
    fail(9)
  rescue ReadError => e
    show(e.text)
    show(label.text)
  end
  Primitive.raise_exception(LabelError.new(label))
end
def show_name(n) = show(name(n))
def raise_name(n) = Primitive.raise_exception(ReadError, name(n))
begin
  show_name(4)
  raise_name(5)
rescue ReadError => e
  show(e.text)
end
