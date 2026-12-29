class BasicObject
end
class Object < BasicObject
end
def take(n) = n
def check(c) = c ? 1 : 2
def none = nil
def drop(v) = nil
t = true
a = take(t ? check(t) : nil)
b = (c = if t then 1 end)
d = take(if t then none; 2 end)
drop(t ? none : nil)
