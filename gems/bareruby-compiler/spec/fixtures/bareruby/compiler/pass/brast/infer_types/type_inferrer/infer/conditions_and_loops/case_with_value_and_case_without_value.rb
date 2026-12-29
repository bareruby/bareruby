class Integer
  def ===(other) = true
end
r = case 1 when 2, 3 then 1.5 end
t = true
s = case when t then 1 else 2_147_483_648 end
