class BasicObject
end
class Object < BasicObject
end
def maybe(c) = c ? 1 : nil
def tri(c) = c ? true : nil
def none = nil
def one = 1
t = true
x = 0
m = maybe(t)
z = nil
if tri(t) then x = 1 end
if m then x = 2 end
if z then x = 3 end
if none then x = 4 end
if 1 then x = 5 end
if one then x = 6 end
if (one; tri(t)) then x = 7 end
