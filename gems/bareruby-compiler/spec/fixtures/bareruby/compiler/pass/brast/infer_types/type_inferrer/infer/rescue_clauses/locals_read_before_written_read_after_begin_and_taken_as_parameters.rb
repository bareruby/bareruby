class BasicObject
end
class Object < BasicObject
end
def m(a)
  1
rescue
  a = 2
  a
end
begin
  1
rescue
  x = x
  y = 2
end
y
