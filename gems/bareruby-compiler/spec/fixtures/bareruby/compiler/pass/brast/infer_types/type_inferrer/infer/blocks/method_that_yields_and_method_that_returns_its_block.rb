class BasicObject
end
class Object < BasicObject
end
class Integer
  Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
  def apply = yield(self)
end
class Object
  def keep(&block) = block
end
a = 2.apply { |x| x + 1 }
k = keep { 1.5 }
n = keep
