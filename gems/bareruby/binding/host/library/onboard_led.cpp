#include <cstdio>

#include "onboard_led.native.hpp"

void BareRuby::OnboardLED::write(bool level) {
  std::puts(level ? "OnboardLED: on" : "OnboardLED: off");
  // A pipe holds the lines until its buffer is full, and a program that blinks the LED in a loop never ends.
  std::fflush(stdout);
}
