#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct NameError_2;
struct Object {};
struct Pin_1 {};
struct NameError_2 {};
::BareRuby::aot::Pin_1* PIN_9{};
bool PIN_9_initialized{};
[[noreturn]] void fail_NameError_3();
void initialize_4(::BareRuby::aot::Pin_1*);
void initialize_5(::BareRuby::aot::NameError_2*);
::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1*);
int32_t number_7(::BareRuby::aot::Pin_1*);
int32_t read_8(::BareRuby::aot::Object*);
[[noreturn]] void fail_NameError_3() {
  ::BareRuby::aot::NameError_2* region_10 = ::BareRuby::allocate_exception<::BareRuby::aot::NameError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_5(region_10);
  throw region_10;
}
void initialize_4(::BareRuby::aot::Pin_1* self_11) {
}
void initialize_5(::BareRuby::aot::NameError_2* self_12) {
}
::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1* region_13) {
  *region_13 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_4(region_13);
  return region_13;
}
int32_t number_7(::BareRuby::aot::Pin_1* self_14) {
  return 3;
}
int32_t read_8(::BareRuby::aot::Object* self_15) {
  int32_t value_18{};
  {
    const std::size_t top_19 = ::BareRuby::exception_top;
    try {
      return ::BareRuby::aot::number_7((PIN_9_initialized ? PIN_9 : (::BareRuby::aot::fail_NameError_3(), nullptr)));
    } catch (::BareRuby::aot::NameError_2* exception_16) {
      ::BareRuby::Handling handling_17{exception_16};
      value_18 = 5;
      ::BareRuby::exception_top = top_19;
      return value_18;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  ::BareRuby::aot::Pin_1 region_20{};
  try {
    {
      ::BareRuby::aot::Object* self_21{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::read_8(self_21));
      ::BareRuby::aot::PIN_9 = ::BareRuby::aot::new_6(&region_20);
      ::BareRuby::aot::PIN_9_initialized = true;
      ::BareRuby::Object::show(::BareRuby::aot::read_8(self_21));
    }
  } catch (...) {
    std::terminate();
  }
}
