class BasicObject
end
class Object < BasicObject
end
def m = yield(1)
r = m { |a| 1 }
s = m { |a, b| 2 }
