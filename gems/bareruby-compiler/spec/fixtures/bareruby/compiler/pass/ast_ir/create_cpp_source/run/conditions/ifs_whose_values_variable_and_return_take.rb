class BasicObject
end
class Object < BasicObject
end
def pick(c) = c ? 1 : nil
def grade(c)
  x = if c then return 1 else 2 end
  return (c ? x : 3)
end
t = true
a = if t then 1 end
b = if t then 2.5 else 3.5 end
n = pick(t)
g = grade(t)
