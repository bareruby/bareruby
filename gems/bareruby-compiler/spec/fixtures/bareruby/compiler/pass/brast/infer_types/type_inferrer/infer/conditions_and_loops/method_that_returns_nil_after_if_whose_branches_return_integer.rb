class BasicObject
end
class Object < BasicObject
end
def k(v)
  if v then return 1 else return 2 end
  return nil
end
s = k(3)
