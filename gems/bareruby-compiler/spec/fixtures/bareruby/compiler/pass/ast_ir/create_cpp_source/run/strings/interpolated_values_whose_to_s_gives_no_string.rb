class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
  Primitive.native_def :show_object, function: :show_object, returns: nil, parameters: { text: String }
end
class String
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Integer
  def to_s = nil
end
class NilClass
  def to_s = 7
end
class Pin
  def initialize(name)
    @name = name if name
  end
  def to_s = @name
  def self.to_s = :pin
end
module Board
  class Led
    def to_s = 2.5
  end
end
show("#{258}")
show("#{nil}")
show("#{Pin}")
show("#{Pin.new("a")}")
show_object("#{Pin.new(nil)}")
show_object("#{Board::Led.new}")
