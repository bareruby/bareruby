class BasicObject
end
class Object < BasicObject
end
def me = self
def call_me = self.me
y = self.me
z = call_me
