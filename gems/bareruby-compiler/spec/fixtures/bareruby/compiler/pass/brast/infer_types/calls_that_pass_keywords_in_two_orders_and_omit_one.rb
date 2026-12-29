class BasicObject
end
class Object < BasicObject
end

def k(a:, b: a) = b
x = k(b: 2.0, a: 1)
y = k(a: 1, b: 3.0)
z = k(a: 1)
