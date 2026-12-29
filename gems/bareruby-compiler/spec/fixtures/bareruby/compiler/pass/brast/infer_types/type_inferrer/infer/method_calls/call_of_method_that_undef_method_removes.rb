module M
  def m = 1
end
class Integer
  include M
  undef_method :m
end
a = 1.m
