class BasicObject
end
class Object < BasicObject
end
class Integer
  Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
  Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
end
class Object
  def keep(&block) = block
end
class Proc
  def call(...) = Primitive.proc_call(...)
end
def run(f) = f.call(3)
r1 = run(keep { |x| x + 1 })
r2 = run(keep { |x| x * 1.5 })
