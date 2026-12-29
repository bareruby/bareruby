class BasicObject
end
class Object < BasicObject
end
def check(c)
  return 1 if c
  if c then 2 elsif c then 3 else 4 end
  5
end
t = true
x = check(t)
if t then x = 6 end
