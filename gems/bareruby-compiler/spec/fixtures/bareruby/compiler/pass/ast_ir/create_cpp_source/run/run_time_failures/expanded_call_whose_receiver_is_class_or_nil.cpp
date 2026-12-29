#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct NoMethodError_1;
struct Object {};
struct NoMethodError_1 {};
[[noreturn]] void fail_NoMethodError_2();
void initialize_3(::BareRuby::aot::NoMethodError_1*);
bool chosen_4(::BareRuby::aot::Object*, bool);
int32_t called_5(::BareRuby::aot::Object*, bool);
[[noreturn]] void fail_NoMethodError_2() {
  ::BareRuby::aot::NoMethodError_1* region_6 = ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_1>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_3(region_6);
  throw region_6;
}
void initialize_3(::BareRuby::aot::NoMethodError_1* self_7) {
}
bool chosen_4(::BareRuby::aot::Object* self_8, bool a_9) {
  if (a_9) {
    return true;
  } else {
    return false;
  }
}
int32_t called_5(::BareRuby::aot::Object* self_10, bool a_11) {
  int32_t value_12{};
  bool receiver_13{};
  int32_t value_16{};
  {
    const std::size_t top_17 = ::BareRuby::exception_top;
    try {
      {
        receiver_13 = ::BareRuby::aot::chosen_4(self_10, a_11);
        if (!(receiver_13)) ::BareRuby::aot::fail_NoMethodError_2();
        {
          value_12 = 1;
          ::BareRuby::Object::show(value_12);
        }
        return 2;
      }
    } catch (::BareRuby::aot::NoMethodError_1* exception_14) {
      ::BareRuby::Handling handling_15{exception_14};
      value_16 = 5;
      ::BareRuby::exception_top = top_17;
      return value_16;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_18{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::called_5(self_18, true));
      ::BareRuby::Object::show(::BareRuby::aot::called_5(self_18, false));
    }
  } catch (...) {
    std::terminate();
  }
}
