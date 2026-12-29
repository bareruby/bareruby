class BasicObject
end
class Object < BasicObject
end
def log = 1
def each_one = yield
def argument(n) = missing(log, n, (nil || (return 2); 0), missing)
def receiver = (nil || (return 3); 0).missing
def assigned
  x = (nil || (return 4); 0)
  missing
end
def expanded(n) = missing(each_one { return n })
def left = (nil || (return 5); 0) && missing
def predicate
  if (nil || (return 6); 0) then missing else missing end
end
def chosen(c)
  x = 0
  if c
    x = 1
  elsif (nil || (return 7); 0)
    missing
  else
    missing
  end
  x
end
def picked(c)
  case
  when c then 1
  when (nil || (return 8); 0), missing then missing
  else missing
  end
end
def second(c)
  case
  when c, (nil || (return 9); 0) then 1
  when missing then missing
  else missing
  end
end
def looped
  while (nil || (return 10); 0)
    missing
  end
  missing
end
def stopped
  while (nil || (break); 0)
    missing
  end
  11
end
def omitted(n = (nil || (return 12); 0)) = missing
def returned
  return (nil || (return 13); 0)
end
class Memo
  def self.get = (@@value ||= (nil || (return 14); 0))
  def self.set = @@value = 15
end
argument(1)
receiver
assigned
expanded(1)
left
predicate
chosen(true)
picked(true)
second(true)
looped
stopped
omitted
returned
Memo.get
Memo.set
