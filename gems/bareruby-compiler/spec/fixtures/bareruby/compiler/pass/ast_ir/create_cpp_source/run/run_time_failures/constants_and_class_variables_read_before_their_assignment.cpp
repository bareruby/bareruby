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
int32_t level_13{};
bool level_13_initialized{};
int32_t LIMIT_14{};
bool LIMIT_14_initialized{};
[[noreturn]] void fail_NameError_3();
void initialize_4(::BareRuby::aot::Pin_1*);
void initialize_5(::BareRuby::aot::NameError_2*);
::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1*);
int32_t level_7(::BareRuby::aot::Pin_1*);
int32_t level_set_8(::BareRuby::aot::Pin_1*, int32_t);
int32_t replace_9(::BareRuby::aot::Pin_1*);
int32_t constant_10(::BareRuby::aot::Object*);
int32_t variable_11(::BareRuby::aot::Object*);
int32_t replaced_12(::BareRuby::aot::Object*);
[[noreturn]] void fail_NameError_3() {
  ::BareRuby::aot::NameError_2* region_15 = ::BareRuby::allocate_exception<::BareRuby::aot::NameError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_5(region_15);
  throw region_15;
}
void initialize_4(::BareRuby::aot::Pin_1* self_16) {
}
void initialize_5(::BareRuby::aot::NameError_2* self_17) {
}
::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1* region_18) {
  *region_18 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_4(region_18);
  return region_18;
}
int32_t level_7(::BareRuby::aot::Pin_1* self_19) {
  return (level_13_initialized ? level_13 : (::BareRuby::aot::fail_NameError_3(), int32_t{}));
}
int32_t level_set_8(::BareRuby::aot::Pin_1* self_20, int32_t value_21) {
  return (level_13 = value_21, level_13_initialized = true, level_13);
}
int32_t replace_9(::BareRuby::aot::Pin_1* self_22) {
  if (!level_13_initialized) ::BareRuby::aot::fail_NameError_3();
  level_13 = 4;
  level_13_initialized = true;
  return level_13;
}
int32_t constant_10(::BareRuby::aot::Object* self_23) {
  int32_t value_26{};
  {
    const std::size_t top_27 = ::BareRuby::exception_top;
    try {
      return (LIMIT_14_initialized ? LIMIT_14 : (::BareRuby::aot::fail_NameError_3(), int32_t{}));
    } catch (::BareRuby::aot::NameError_2* exception_24) {
      ::BareRuby::Handling handling_25{exception_24};
      value_26 = 5;
      ::BareRuby::exception_top = top_27;
      return value_26;
    }
  }
}
int32_t variable_11(::BareRuby::aot::Object* self_28) {
  int32_t value_32{};
  {
    const std::size_t top_33 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Pin_1 region_29{};
      return ::BareRuby::aot::level_7(::BareRuby::aot::new_6(&region_29));
    } catch (::BareRuby::aot::NameError_2* exception_30) {
      ::BareRuby::Handling handling_31{exception_30};
      value_32 = 6;
      ::BareRuby::exception_top = top_33;
      return value_32;
    }
  }
}
int32_t replaced_12(::BareRuby::aot::Object* self_34) {
  int32_t value_38{};
  {
    const std::size_t top_39 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Pin_1 region_35{};
      return ::BareRuby::aot::replace_9(::BareRuby::aot::new_6(&region_35));
    } catch (::BareRuby::aot::NameError_2* exception_36) {
      ::BareRuby::Handling handling_37{exception_36};
      value_38 = 7;
      ::BareRuby::exception_top = top_39;
      return value_38;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_40{&main_object};
      ::BareRuby::aot::Pin_1 region_41{};
      ::BareRuby::Object::show(::BareRuby::aot::constant_10(self_40));
      ::BareRuby::Object::show(::BareRuby::aot::variable_11(self_40));
      ::BareRuby::Object::show(::BareRuby::aot::replaced_12(self_40));
      ::BareRuby::aot::LIMIT_14 = 2;
      ::BareRuby::aot::LIMIT_14_initialized = true;
      ::BareRuby::aot::level_set_8(::BareRuby::aot::new_6(&region_41), 3);
      ::BareRuby::Object::show(::BareRuby::aot::constant_10(self_40));
      ::BareRuby::Object::show(::BareRuby::aot::variable_11(self_40));
      ::BareRuby::Object::show(::BareRuby::aot::replaced_12(self_40));
    }
  } catch (...) {
    std::terminate();
  }
}
