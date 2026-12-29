class BasicObject
end
class Object < BasicObject
end
def n(t)
  x = 1
  if (x = nil; t) then return 0 else return 1 end
  y = x
end
n(true)
