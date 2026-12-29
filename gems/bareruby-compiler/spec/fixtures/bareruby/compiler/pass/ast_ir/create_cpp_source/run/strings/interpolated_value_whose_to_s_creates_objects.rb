class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
end
class String
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Unit
  def initialize(text)
    @text = text
  end
  def text = @text
end
class Pin
  def initialize(name)
    @name = name
  end
  def to_s = Unit.new(@name).text || ""
end
show("(#{Pin.new("a")}#{Pin.new("b")})")
