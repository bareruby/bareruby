class BasicObject
end
class Object < BasicObject
end
def maybe(c) = c ? 1 : nil
def take(n) = n
t = true
l = t ? maybe(t) : 3_000_000_000
k = take(t ? maybe(t) : 3_000_000_000)
