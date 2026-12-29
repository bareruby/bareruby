class BasicObject
end
class Object < BasicObject
end
def ret(a)
  return a
end
def ret0
  return
end
s = ret(1.5)
t = ret0
