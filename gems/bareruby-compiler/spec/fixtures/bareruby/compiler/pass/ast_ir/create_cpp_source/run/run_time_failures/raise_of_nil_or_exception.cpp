#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Boom_1;
struct TypeError_2;
struct Object {};
struct Boom_1 {
  ::BareRuby::Nilable<int32_t> code{};
};
struct TypeError_2 {};
[[noreturn]] void fail_TypeError_3();
void initialize_4(::BareRuby::aot::TypeError_2*);
::BareRuby::aot::Boom_1* new_5(::BareRuby::aot::Boom_1*);
int32_t initialize_6(::BareRuby::aot::Boom_1*);
int32_t code_7(::BareRuby::aot::Boom_1*);
::BareRuby::aot::Boom_1* created_8(::BareRuby::aot::Object*, ::BareRuby::aot::Boom_1*, bool);
bool chosen_9(::BareRuby::aot::Object*, bool);
int32_t instance_10(::BareRuby::aot::Object*, bool);
int32_t class_value_11(::BareRuby::aot::Object*, bool);
[[noreturn]] void fail_TypeError_3() {
  ::BareRuby::aot::TypeError_2* region_12 = ::BareRuby::allocate_exception<::BareRuby::aot::TypeError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_4(region_12);
  throw region_12;
}
void initialize_4(::BareRuby::aot::TypeError_2* self_13) {
}
::BareRuby::aot::Boom_1* new_5(::BareRuby::aot::Boom_1* region_14) {
  *region_14 = ::BareRuby::aot::Boom_1{};
  ::BareRuby::aot::initialize_6(region_14);
  return region_14;
}
int32_t initialize_6(::BareRuby::aot::Boom_1* self_15) {
  return (self_15->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
}
int32_t code_7(::BareRuby::aot::Boom_1* self_16) {
  if (self_16->code.present) {
    return self_16->code.value;
  } else {
    return 0;
  }
}
::BareRuby::aot::Boom_1* created_8(::BareRuby::aot::Object* self_17, ::BareRuby::aot::Boom_1* region_18, bool a_19) {
  if (a_19) {
    return ::BareRuby::aot::new_5(region_18);
  } else {
    return nullptr;
  }
}
bool chosen_9(::BareRuby::aot::Object* self_20, bool a_21) {
  if (a_21) {
    return true;
  } else {
    return false;
  }
}
int32_t instance_10(::BareRuby::aot::Object* self_22, bool a_23) {
  ::BareRuby::aot::Boom_1* exception_25{};
  int32_t value_28{};
  int32_t value_32{};
  ::BareRuby::aot::Boom_1 region_24{};
  {
    const std::size_t top_29 = ::BareRuby::exception_top;
    try {
      exception_25 = ::BareRuby::aot::created_8(self_22, &region_24, a_23);
      if (exception_25 == nullptr) ::BareRuby::aot::fail_TypeError_3();
      if (::BareRuby::handled != nullptr && ::BareRuby::handled != exception_25) std::terminate();
      throw exception_25;
    } catch (::BareRuby::aot::Boom_1* e_26) {
      ::BareRuby::Handling handling_27{e_26};
      value_28 = ::BareRuby::aot::code_7(e_26);
      ::BareRuby::exception_top = top_29;
      return value_28;
    } catch (::BareRuby::aot::TypeError_2* exception_30) {
      ::BareRuby::Handling handling_31{exception_30};
      value_32 = 7;
      ::BareRuby::exception_top = top_29;
      return value_32;
    }
  }
}
int32_t class_value_11(::BareRuby::aot::Object* self_33, bool a_34) {
  int32_t value_38{};
  int32_t value_42{};
  {
    const std::size_t top_39 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Boom_1* region_35 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
      if (!((::BareRuby::aot::chosen_9(self_33, a_34)))) ::BareRuby::aot::fail_TypeError_3();
      if (::BareRuby::handled != nullptr) std::terminate();
      ::BareRuby::aot::initialize_6(region_35);
      throw region_35;
    } catch (::BareRuby::aot::Boom_1* e_36) {
      ::BareRuby::Handling handling_37{e_36};
      value_38 = ::BareRuby::aot::code_7(e_36);
      ::BareRuby::exception_top = top_39;
      return value_38;
    } catch (::BareRuby::aot::TypeError_2* exception_40) {
      ::BareRuby::Handling handling_41{exception_40};
      value_42 = 7;
      ::BareRuby::exception_top = top_39;
      return value_42;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_43{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::instance_10(self_43, true));
      ::BareRuby::Object::show(::BareRuby::aot::instance_10(self_43, false));
      ::BareRuby::Object::show(::BareRuby::aot::class_value_11(self_43, true));
      ::BareRuby::Object::show(::BareRuby::aot::class_value_11(self_43, false));
    }
  } catch (...) {
    std::terminate();
  }
}
