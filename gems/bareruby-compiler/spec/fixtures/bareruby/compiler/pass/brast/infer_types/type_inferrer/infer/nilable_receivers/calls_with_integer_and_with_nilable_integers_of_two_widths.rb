class BasicObject
end
class Object < BasicObject
end
def f(v) = v
t = true
a = (t ? 1 : nil)
b = (t ? 2_147_483_648 : nil)
f(1)
f(a)
f(b)
