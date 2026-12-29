class BasicObject
end
class Object < BasicObject
end
def f(v) = v
x = nil
t = true
while t
  f(x)
  x = 1
end
