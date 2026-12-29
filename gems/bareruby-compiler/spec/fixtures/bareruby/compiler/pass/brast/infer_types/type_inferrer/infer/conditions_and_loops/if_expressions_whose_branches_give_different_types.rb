t = true
a = if t then 1 end
b = (t ? 1 : 2_147_483_648)
c = (t ? true : nil)
