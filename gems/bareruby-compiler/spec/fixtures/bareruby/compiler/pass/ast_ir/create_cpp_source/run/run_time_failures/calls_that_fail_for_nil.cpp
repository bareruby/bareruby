#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct NoMethodError_1;
struct TypeError_2;
struct ArgumentError_3;
struct Object {};
struct NoMethodError_1 {};
struct TypeError_2 {};
struct ArgumentError_3 {};
[[noreturn]] void fail_NoMethodError_4();
[[noreturn]] void fail_TypeError_5();
[[noreturn]] void fail_ArgumentError_6();
void initialize_7(::BareRuby::aot::NoMethodError_1*);
void initialize_8(::BareRuby::aot::TypeError_2*);
void initialize_9(::BareRuby::aot::ArgumentError_3*);
int32_t twice_10(int32_t, int32_t);
int32_t one_11(int32_t);
::BareRuby::Nilable<int32_t> maybe_12(::BareRuby::aot::Object*, bool);
int32_t said_13(::BareRuby::aot::Object*, int32_t);
int32_t receiver_14(::BareRuby::aot::Object*, bool);
int32_t argument_15(::BareRuby::aot::Object*, bool);
int32_t number_16(::BareRuby::aot::Object*, bool);
[[noreturn]] void fail_NoMethodError_4() {
  ::BareRuby::aot::NoMethodError_1* region_17 = ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_1>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_7(region_17);
  throw region_17;
}
[[noreturn]] void fail_TypeError_5() {
  ::BareRuby::aot::TypeError_2* region_18 = ::BareRuby::allocate_exception<::BareRuby::aot::TypeError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_8(region_18);
  throw region_18;
}
[[noreturn]] void fail_ArgumentError_6() {
  ::BareRuby::aot::ArgumentError_3* region_19 = ::BareRuby::allocate_exception<::BareRuby::aot::ArgumentError_3>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_9(region_19);
  throw region_19;
}
void initialize_7(::BareRuby::aot::NoMethodError_1* self_20) {
}
void initialize_8(::BareRuby::aot::TypeError_2* self_21) {
}
void initialize_9(::BareRuby::aot::ArgumentError_3* self_22) {
}
int32_t twice_10(int32_t self_23, int32_t value_24) {
  return 1;
}
int32_t one_11(int32_t self_25) {
  return 1;
}
::BareRuby::Nilable<int32_t> maybe_12(::BareRuby::aot::Object* self_26, bool a_27) {
  if (a_27) {
    return ::BareRuby::Nilable<int32_t>{true, 3};
  } else {
    return ::BareRuby::Nilable<int32_t>{};
  }
}
int32_t said_13(::BareRuby::aot::Object* self_28, int32_t value_29) {
  ::BareRuby::Object::show(value_29);
  return value_29;
}
int32_t receiver_14(::BareRuby::aot::Object* self_30, bool a_31) {
  ::BareRuby::Nilable<int32_t> arg_32{};
  int32_t arg_33{};
  int32_t value_36{};
  {
    const std::size_t top_37 = ::BareRuby::exception_top;
    try {
      return (arg_32 = ::BareRuby::aot::maybe_12(self_30, a_31), arg_33 = ::BareRuby::aot::said_13(self_30, 2), (arg_32.present ? static_cast<void>(0) : ::BareRuby::aot::fail_NoMethodError_4()), ::BareRuby::aot::twice_10(arg_32.value, arg_33));
    } catch (::BareRuby::aot::NoMethodError_1* exception_34) {
      ::BareRuby::Handling handling_35{exception_34};
      value_36 = 5;
      ::BareRuby::exception_top = top_37;
      return value_36;
    }
  }
}
int32_t argument_15(::BareRuby::aot::Object* self_38, bool a_39) {
  ::BareRuby::Nilable<int32_t> arg_40{};
  int32_t value_43{};
  {
    const std::size_t top_44 = ::BareRuby::exception_top;
    try {
      (arg_40 = ::BareRuby::aot::maybe_12(self_38, a_39), (arg_40.present ? static_cast<void>(::BareRuby::Object::show(arg_40.value)) : ::BareRuby::aot::fail_TypeError_5()));
      return 6;
    } catch (::BareRuby::aot::TypeError_2* exception_41) {
      ::BareRuby::Handling handling_42{exception_41};
      value_43 = 7;
      ::BareRuby::exception_top = top_44;
      return value_43;
    }
  }
}
int32_t number_16(::BareRuby::aot::Object* self_45, bool a_46) {
  ::BareRuby::Nilable<int32_t> arg_47{};
  int32_t value_50{};
  {
    const std::size_t top_51 = ::BareRuby::exception_top;
    try {
      return (arg_47 = ::BareRuby::aot::maybe_12(self_45, a_46), (arg_47.present ? static_cast<void>(0) : ::BareRuby::aot::fail_ArgumentError_6()), ::BareRuby::aot::one_11(arg_47.value));
    } catch (::BareRuby::aot::ArgumentError_3* exception_48) {
      ::BareRuby::Handling handling_49{exception_48};
      value_50 = 7;
      ::BareRuby::exception_top = top_51;
      return value_50;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_52{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::receiver_14(self_52, true));
      ::BareRuby::Object::show(::BareRuby::aot::receiver_14(self_52, false));
      ::BareRuby::Object::show(::BareRuby::aot::argument_15(self_52, true));
      ::BareRuby::Object::show(::BareRuby::aot::argument_15(self_52, false));
      ::BareRuby::Object::show(::BareRuby::aot::number_16(self_52, true));
      ::BareRuby::Object::show(::BareRuby::aot::number_16(self_52, false));
    }
  } catch (...) {
    std::terminate();
  }
}
