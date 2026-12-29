module M
  def m = 1
end
module N
  def m = 1.5
end
class Integer
  include M
  include N
end
a = 1.m
