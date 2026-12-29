class BasicObject
end
class Object < BasicObject
end
def f(c)
  return 1 if c
  3_000_000_000
end
a = f(true)
