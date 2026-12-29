class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
  Primitive.native_def :same?, function: :same_p, returns: Bool, parameters: { left: String, right: String }
  Primitive.native_def :echo, function: :echo, returns: String, parameters: { text: String }
end
class String
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Memo
  def initialize(text)
    @text = text if text
  end
  def text = @text
end
def fixed = "fixed"
def pick(wanted) = (fixed if wanted)
show("q\"\\\0\n1é")
show("")
show(echo("back"))
show(pick(true) || "none")
show(pick(false) || "none")
show(Memo.new("kept").text || "none")
def tag(_value) = "tag"
show("same") if same?(tag(1), tag(1.5))
show("other") unless same?("fixed", "fixed")
"unused"
show("last") if "always"
