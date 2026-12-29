class BasicObject
end
class Object < BasicObject
end
def flag = true
def take(n) = n
t = true
w = case
    when t, flag then 1
    when flag then nil
    end
case
when t then w = 2
else w = 3
end
v = take(case when t then 4 when flag then 5 end)
