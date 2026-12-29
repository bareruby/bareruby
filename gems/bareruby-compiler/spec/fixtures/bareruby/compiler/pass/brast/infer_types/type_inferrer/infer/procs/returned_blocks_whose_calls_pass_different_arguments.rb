class BasicObject
end
class Object < BasicObject
end
class Object
  def keep(&block) = block
end
class Proc
  def call(...) = Primitive.proc_call(...)
end
a = keep { |x| 0 }
b = keep { |x| 0 }
a.call(1)
b.call(1.5)
