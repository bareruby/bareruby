class BasicObject
end
class Object < BasicObject
end
def maybe(c) = c ? 1 : nil
def tri(c) = c ? true : nil
def take(n) = n
t = true
y = maybe(t) || 5
z = maybe(t) && 2.5
b = tri(t) && t
t && (b = nil)
t || (b = nil)
v = maybe(t)
v ||= 3
a = take(maybe(t) || 8)
u = take(v || 9)
e = take(nil || 4)
w = 1 && 2.5
