class BasicObject
end
class Object < BasicObject
end
class Class
end
class Object
  Primitive.builtin_def :lambda, returns: Proc, parameters: {}
end
class Proc
  def call(...) = Primitive.proc_call(...)
end
class I
  def self.lambda = super { |x| return 1 }
end
class J
  def self.lambda = super
end
l = I.lambda
n = l.call(3)
o = l.call(3, 4)
m = J.lambda { |x| x }
