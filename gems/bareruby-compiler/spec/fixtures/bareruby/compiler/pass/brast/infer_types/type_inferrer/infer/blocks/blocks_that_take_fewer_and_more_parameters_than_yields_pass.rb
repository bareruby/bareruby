class BasicObject
end
class Object < BasicObject
end
def m = (yield(1, 2); yield(3))
r = m { |a, b, c = 2.5| b }
s = m { |a| a }
