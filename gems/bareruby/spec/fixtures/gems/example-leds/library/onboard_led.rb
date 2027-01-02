# frozen_string_literal: true

class OnboardLED
  def on = write(true)
  def off = write(false)
end
