class BasicObject
end
class Object < BasicObject
end
def flag(b) = b
def left(c, d)
  while (c ? (break 8) : d)
    d = false
  end
end
def again(c, d)
  until (d = flag(c); c ? c : (c = true; next))
    d = false
  end
  d
end
left(true, false)
again(false, true)
