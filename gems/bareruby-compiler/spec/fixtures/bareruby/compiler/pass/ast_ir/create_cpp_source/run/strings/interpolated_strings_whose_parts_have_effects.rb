class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
end
class String
end
class Integer
  Primitive.native_def :to_s, function: :digit, returns: String, parameters: { self: Int }
  Primitive.native_def :==, function: :eq, returns: Bool, parameters: { self: Int, other: Int }
end
class NilClass
  def to_s = ""
end
def step(text)
  show(text)
  text
end
def leave(number)
  show("#{step("c")}#{return if number == 1; number}#{step("d")}")
end
a = 1
show("<#{a}#{a = 2; a}\n#{a}>")
show("#{step("a")}-#{"#{step("b")}#{a}"}")
leave(1)
leave(2)
b = nil
b = 3 if a == 1
show("[#{b}#{}#{"é"}]")
"#{step("e")}"
