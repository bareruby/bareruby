#include <chrono>
#include <cstdint>
#include <thread>

#include "kernel.native.hpp"

namespace {
const std::chrono::steady_clock::time_point program_start = std::chrono::steady_clock::now();

// asleep, asleep_ms, and asleep_us share the time when one of them returned last.
int64_t last_return_us = 0;

int64_t elapsed_us() {
  auto elapsed = std::chrono::steady_clock::now() - program_start;
  return std::chrono::duration_cast<std::chrono::microseconds>(elapsed).count();
}

void wait_since_last_return(int64_t us) {
  int64_t remaining_us = last_return_us + us - elapsed_us();
  if (remaining_us > 0) {
    std::this_thread::sleep_for(std::chrono::microseconds(remaining_us));
  }
  last_return_us = elapsed_us();
}
}

int32_t BareRuby::Kernel::sleep_ms(int32_t ms) {
  if (ms <= 0) {
    return 0;
  }
  std::this_thread::sleep_for(std::chrono::milliseconds(ms));
  return ms;
}

void BareRuby::Kernel::asleep(int32_t sec) {
  wait_since_last_return(static_cast<int64_t>(sec) * 1000000);
}

void BareRuby::Kernel::asleep_ms(int32_t ms) {
  wait_since_last_return(static_cast<int64_t>(ms) * 1000);
}

void BareRuby::Kernel::asleep_us(int32_t us) {
  wait_since_last_return(us);
}

int32_t BareRuby::Kernel::ticks_ms() {
  // The conversion through uint32_t drops the upper bits, so the value wraps around after the maximum of Int.
  return static_cast<int32_t>(static_cast<uint32_t>(elapsed_us() / 1000));
}
