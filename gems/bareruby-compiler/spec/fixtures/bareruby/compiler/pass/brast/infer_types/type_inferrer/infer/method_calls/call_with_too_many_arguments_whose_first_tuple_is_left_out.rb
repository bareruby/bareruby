class BasicObject
end
class Object < BasicObject
end
def m(a) = a
x = nil
while true
  y = m(x)
  x = 1
end
z = m(1, 2)
