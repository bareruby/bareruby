class BasicObject
end
class Object < BasicObject
end
def flag(b) = b
def outer(c, d)
  while c
    until d
      d = flag(c)
      next flag(d) if d
      break
    end
    c = d ? false : flag(c)
  end
  2
end
outer(true, false)
flag(true) while (t = false; t)
