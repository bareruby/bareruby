class BasicObject
end
class Object < BasicObject
end
class Array
  def length = Primitive.array_length
  def []=(index, value)
    Primitive.array_store(index, value)
  end
end
def mk(x) = []
a = mk(1)
b = mk(1.5)
a.length
b.length
a[0] = 1
b[0] = 1.5
