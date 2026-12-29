class BasicObject
end
class Object < BasicObject
end
def m(t)
  if t then return 1 else return 2 end
end
r = m(true)
