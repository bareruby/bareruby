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
class String
end
class MyStr < String
  def to_s = "y"
end
m = MyStr.new
e = "#{m}"
