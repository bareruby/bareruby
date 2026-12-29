begin
  1
rescue StandardError => e
  retry
else
  2
ensure
  3
end
