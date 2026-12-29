class BasicObject
end
class Object < BasicObject
end
class Array
  def []=(index, value)
    Primitive.array_store(index, value)
  end
end
a = [1, 2]
a[-1] = 5
b = (a[3_000_000_000] = 6)
c = [2.5, nil]
c[0] = nil
c[1] = 3.5
d = [nil]
d[0] = nil
e = [a, nil]
e[1] = a
