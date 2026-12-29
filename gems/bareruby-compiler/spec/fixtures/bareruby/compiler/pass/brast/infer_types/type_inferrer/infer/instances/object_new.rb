class BasicObject
  def initialize; end
end
class Object < BasicObject
end
class Class
  def new(...)
    Primitive.new_instance(...)
  end
end
o = Object.new
