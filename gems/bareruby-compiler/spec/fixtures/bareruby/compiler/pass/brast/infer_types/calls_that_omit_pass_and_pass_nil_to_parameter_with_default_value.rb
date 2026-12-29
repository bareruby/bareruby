class BasicObject
end
class Object < BasicObject
end

def h(x, y = x) = y
a = h(1)
b = h(1, 2.0)
c = h(1, nil)
