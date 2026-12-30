#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct ArgumentError_2;
struct Object {};
struct Pin_1 {};
struct ArgumentError_2 {};
::BareRuby::aot::Pin_1* last_10{};
[[noreturn]] void fail_ArgumentError_3(::BareRuby::aot::Pin_1*);
void initialize_4(::BareRuby::aot::Pin_1*);
::BareRuby::aot::Pin_1* new_5(::BareRuby::aot::Pin_1*);
int32_t number_6(::BareRuby::aot::Pin_1*);
::BareRuby::aot::Pin_1* initialize_7(::BareRuby::aot::ArgumentError_2*, ::BareRuby::aot::Pin_1*);
int32_t size_8(int32_t);
int32_t failed_9(::BareRuby::aot::Object*, ::BareRuby::aot::Pin_1*, bool);
[[noreturn]] void fail_ArgumentError_3(::BareRuby::aot::Pin_1* region_11) {
  ::BareRuby::aot::ArgumentError_2* region_12 = ::BareRuby::allocate_exception<::BareRuby::aot::ArgumentError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_7(region_12, region_11);
  throw region_12;
}
void initialize_4(::BareRuby::aot::Pin_1* self_13) {
}
::BareRuby::aot::Pin_1* new_5(::BareRuby::aot::Pin_1* region_14) {
  *region_14 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_4(region_14);
  return region_14;
}
int32_t number_6(::BareRuby::aot::Pin_1* self_15) {
  return 8;
}
::BareRuby::aot::Pin_1* initialize_7(::BareRuby::aot::ArgumentError_2* self_16, ::BareRuby::aot::Pin_1* region_17) {
  return (last_10 = ::BareRuby::aot::new_5(region_17));
}
int32_t size_8(int32_t self_18) {
  return 1;
}
int32_t failed_9(::BareRuby::aot::Object* self_19, ::BareRuby::aot::Pin_1* region_20, bool a_21) {
  ::BareRuby::Nilable<int32_t> arg_22{};
  int32_t value_25{};
  {
    const std::size_t top_26 = ::BareRuby::exception_top;
    try {
      return (arg_22 = (a_21 ? ::BareRuby::Nilable<int32_t>{true, 3} : ::BareRuby::Nilable<int32_t>{}), (arg_22.present ? static_cast<void>(0) : ::BareRuby::aot::fail_ArgumentError_3(region_20)), ::BareRuby::aot::size_8(arg_22.value));
    } catch (::BareRuby::aot::ArgumentError_2* exception_23) {
      ::BareRuby::Handling handling_24{exception_23};
      value_25 = 5;
      ::BareRuby::exception_top = top_26;
      return value_25;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  ::BareRuby::aot::Pin_1 region_27{};
  ::BareRuby::aot::Pin_1 region_28{};
  try {
    {
      ::BareRuby::aot::Object* self_29{&main_object};
      ::BareRuby::aot::Pin_1* last_30{};
      ::BareRuby::Object::show(::BareRuby::aot::failed_9(self_29, &region_27, false));
      ::BareRuby::Object::show(::BareRuby::aot::failed_9(self_29, &region_28, false));
      last_30 = ::BareRuby::aot::last_10;
      ::BareRuby::Object::show((last_30 != nullptr ? ::BareRuby::aot::number_6(last_30) : 0));
    }
  } catch (...) {
    std::terminate();
  }
}
