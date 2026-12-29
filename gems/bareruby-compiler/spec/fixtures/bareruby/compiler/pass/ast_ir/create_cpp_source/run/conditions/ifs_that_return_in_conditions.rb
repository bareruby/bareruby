class BasicObject
end
class Object < BasicObject
end
def flag(b) = b
def first(c, d)
  if (flag(d); c ? (return 1) : d)
    2
  else
    3
  end
end
def second(c, d)
  if d
    4
  elsif (c ? (return 5) : d)
    6
  else
    7
  end
end
def later(c, d)
  case
  when d, c ? (return 8) : d then 9
  else 10
  end
end
first(true, false)
second(true, false)
later(true, false)
