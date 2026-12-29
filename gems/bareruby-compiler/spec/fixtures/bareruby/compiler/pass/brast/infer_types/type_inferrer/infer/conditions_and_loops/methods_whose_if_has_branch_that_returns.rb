class BasicObject
end
class Object < BasicObject
end
def f(c)
  x = if c then return 1.5 else 2.5 end
  x
end
def g(c)
  if c then y = 1 else return 2 end
  y
end
f(true)
g(true)
