#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct ArgumentError_2;
struct NoMethodError_3;
struct Object {};
struct Pin_1 {
  ::BareRuby::Nilable<int32_t> level{};
};
struct ArgumentError_2 {};
struct NoMethodError_3 {};
[[noreturn]] void fail_ArgumentError_4();
[[noreturn]] void fail_NoMethodError_5();
void initialize_6(::BareRuby::aot::Pin_1*);
void initialize_7(::BareRuby::aot::ArgumentError_2*);
void initialize_8(::BareRuby::aot::NoMethodError_3*);
::BareRuby::aot::Pin_1* new_9(::BareRuby::aot::Pin_1*);
int32_t level_set_10(::BareRuby::aot::Pin_1*, int32_t);
::BareRuby::aot::Pin_1* pin_11(::BareRuby::aot::Object*, ::BareRuby::aot::Pin_1*, bool);
int32_t said_12(::BareRuby::aot::Object*, int32_t);
int32_t number_13(::BareRuby::aot::Object*, bool);
int32_t written_14(::BareRuby::aot::Object*, bool);
[[noreturn]] void fail_ArgumentError_4() {
  ::BareRuby::aot::ArgumentError_2* region_15 = ::BareRuby::allocate_exception<::BareRuby::aot::ArgumentError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_7(region_15);
  throw region_15;
}
[[noreturn]] void fail_NoMethodError_5() {
  ::BareRuby::aot::NoMethodError_3* region_16 = ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_3>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_8(region_16);
  throw region_16;
}
void initialize_6(::BareRuby::aot::Pin_1* self_17) {
}
void initialize_7(::BareRuby::aot::ArgumentError_2* self_18) {
}
void initialize_8(::BareRuby::aot::NoMethodError_3* self_19) {
}
::BareRuby::aot::Pin_1* new_9(::BareRuby::aot::Pin_1* region_20) {
  *region_20 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_6(region_20);
  return region_20;
}
int32_t level_set_10(::BareRuby::aot::Pin_1* self_21, int32_t forwarded_22) {
  return (self_21->level = ::BareRuby::Nilable<int32_t>{true, forwarded_22}).value;
}
::BareRuby::aot::Pin_1* pin_11(::BareRuby::aot::Object* self_23, ::BareRuby::aot::Pin_1* region_24, bool a_25) {
  if (a_25) {
    return ::BareRuby::aot::new_9(region_24);
  } else {
    return nullptr;
  }
}
int32_t said_12(::BareRuby::aot::Object* self_26, int32_t value_27) {
  ::BareRuby::Object::show(value_27);
  return value_27;
}
int32_t number_13(::BareRuby::aot::Object* self_28, bool a_29) {
  ::BareRuby::aot::Pin_1* arg_31{};
  int32_t value_34{};
  {
    const std::size_t top_35 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Pin_1 region_30{};
      arg_31 = ::BareRuby::aot::pin_11(self_28, &region_30, a_29);
      if (arg_31 != nullptr) {
        ::BareRuby::aot::said_12(self_28, 3);
        ::BareRuby::aot::fail_ArgumentError_4();
      }
      return 1;
    } catch (::BareRuby::aot::ArgumentError_2* exception_32) {
      ::BareRuby::Handling handling_33{exception_32};
      value_34 = 5;
      ::BareRuby::exception_top = top_35;
      return value_34;
    }
  }
}
int32_t written_14(::BareRuby::aot::Object* self_36, bool a_37) {
  ::BareRuby::aot::Pin_1* arg_39{};
  int32_t arg_40{};
  int32_t value_43{};
  {
    const std::size_t top_44 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Pin_1 region_38{};
      (arg_39 = ::BareRuby::aot::pin_11(self_36, &region_38, a_37), arg_40 = ::BareRuby::aot::said_12(self_36, 3), (arg_39 != nullptr ? static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_5()), ::BareRuby::aot::level_set_10(arg_39, arg_40));
      return 2;
    } catch (::BareRuby::aot::NoMethodError_3* exception_41) {
      ::BareRuby::Handling handling_42{exception_41};
      value_43 = 6;
      ::BareRuby::exception_top = top_44;
      return value_43;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_45{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::number_13(self_45, false));
      ::BareRuby::Object::show(::BareRuby::aot::number_13(self_45, true));
      ::BareRuby::Object::show(::BareRuby::aot::written_14(self_45, true));
      ::BareRuby::Object::show(::BareRuby::aot::written_14(self_45, false));
    }
  } catch (...) {
    std::terminate();
  }
}
