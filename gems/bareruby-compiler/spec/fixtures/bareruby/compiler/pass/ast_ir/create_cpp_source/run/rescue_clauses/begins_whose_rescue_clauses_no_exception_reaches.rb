class BasicObject
end
class Object < BasicObject
end
def same(n) = n
def pick(c)
  begin
    return 1 if c
  rescue
    nil
  else
    2
  end
end
a = begin
  b = 3
  b
rescue => e
  4
end
c = begin
  same(5)
rescue
  6
else
  7.5
end
d = same((8 rescue nil))
e = pick(true)
f = pick(false)
