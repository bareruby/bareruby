class BasicObject
end
class Object < BasicObject
end
def take(n) = n
def nest(c)
  y = nil
  x = (y = (c ? (return 4) : 5))
  x
end
def pass(c) = take(z = (c ? (return 6) : 7))
nest(true)
pass(true)
