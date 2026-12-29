class BasicObject
end
class Object < BasicObject
end
def id(n) = n
def label(key:) = key
def back(c) = label(key: 1, key: c ? (return 2) : 3)
label(key: id(4), key: id(5))
label(key: id(6), key: 7)
label(key: 8, key: id(9))
back(true)
