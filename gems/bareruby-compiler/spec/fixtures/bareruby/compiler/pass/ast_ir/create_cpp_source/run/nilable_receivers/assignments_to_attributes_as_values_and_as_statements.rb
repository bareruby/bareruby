class BasicObject
end
class Object < BasicObject
end
class Integer
  def level = nil
  def level=(v)
    v ? true : false
  end
end
def pick(c, v)
  c ? v : nil
end
def put(v)
  3.level = v
end
def clear
  return (3.level = nil)
end
a = (3.level = 2)
b = (pick(true, 1) ? 4 : 5).level = pick(true, 1) ? 6 : 7
4.level = pick(true, 8) ? 9 : 10
4.level = 11
c = put(12)
clear
d = (4.level ||= 13)
e = (4.level = nil)
