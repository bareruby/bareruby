class BasicObject
end
class Object < BasicObject
end
def area(width, height = 6, scale: 1.5) = height
def forward(width, ...) = area(width, ...)
def all(...) = area(...)
forward(1, 2, scale: 2.5)
all(3)
