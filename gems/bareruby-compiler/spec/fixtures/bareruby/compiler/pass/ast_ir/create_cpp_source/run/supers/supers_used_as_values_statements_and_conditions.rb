class BasicObject
end
class Object < BasicObject
end
class Base
  def self.find(c) = (4 if c)
  def self.none(c) = nil
  def self.flag(c) = c
end
class Memo < Base
  def self.once = yield
  def self.find(c)
    x = super
    once { super(true) } if x
    once { x = super(true) }
    x
  end
  def self.none(c)
    super
    x = super
    c
  end
  def self.flag(c)
    while super
      c = false
    end
    super && super(true)
  end
end
a = Memo.find(false)
b = Memo.none(true)
d = Memo.flag(true)
