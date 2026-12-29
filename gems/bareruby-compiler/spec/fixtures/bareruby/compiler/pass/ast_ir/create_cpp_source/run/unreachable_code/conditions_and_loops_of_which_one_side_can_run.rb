class BasicObject
end
class Object < BasicObject
end
def yes(c) = c
def take(n) = n
def log = 1
NONE = nil
missing if false
a = nil && missing
b = false && missing
c = 5 || missing
d = true || missing
e = (log; nil) && missing
if nil
  missing
elsif yes(false)
  f = 4
else
  f = 5
end
if yes(true)
  f = 6
elsif (log; false)
  missing
else
  f = 7
end
g = take(false ? missing : 8)
h = take((log; nil) ? missing : 9)
i = take(log || missing)
NONE &&= missing
j = (NONE &&= missing)
missing while false
while (log; nil)
  missing
end
missing until true
log || missing
5 || missing
