class BasicObject
end
class Object < BasicObject
end
def pick(n)
  return (n; 2.5)
end
a = (1; 2)
b = (c = (a = 3; 4.5))
d = pick(a = (c; 5))
