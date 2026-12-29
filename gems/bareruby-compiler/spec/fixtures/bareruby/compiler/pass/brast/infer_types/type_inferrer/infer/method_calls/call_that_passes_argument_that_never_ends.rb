class BasicObject
end
class Object < BasicObject
end
def k(v) = v
t = true
while t
  k((nil || (break); 2))
end
