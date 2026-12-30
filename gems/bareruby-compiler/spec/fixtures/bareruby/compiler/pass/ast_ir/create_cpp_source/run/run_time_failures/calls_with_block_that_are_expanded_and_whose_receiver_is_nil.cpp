#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct NoMethodError_2;
struct Object {};
struct Pin_1 {};
struct NoMethodError_2 {};
[[noreturn]] void fail_NoMethodError_3();
void initialize_4(::BareRuby::aot::Pin_1*);
void initialize_5(::BareRuby::aot::Object*);
void initialize_6(::BareRuby::aot::NoMethodError_2*);
::BareRuby::aot::Pin_1* new_7(::BareRuby::aot::Pin_1*);
::BareRuby::aot::Object* new_8(::BareRuby::aot::Object*);
int32_t said_9(int32_t);
int32_t said_10(::BareRuby::aot::Object*, int32_t);
::BareRuby::aot::Pin_1* pin_11(::BareRuby::aot::Object*, ::BareRuby::aot::Pin_1*, bool);
int32_t added_12(::BareRuby::aot::Object*, bool);
int32_t empty_13(::BareRuby::aot::Object*, bool);
[[noreturn]] void fail_NoMethodError_3() {
  ::BareRuby::aot::NoMethodError_2* region_14 = ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_6(region_14);
  throw region_14;
}
void initialize_4(::BareRuby::aot::Pin_1* self_15) {
}
void initialize_5(::BareRuby::aot::Object* self_16) {
}
void initialize_6(::BareRuby::aot::NoMethodError_2* self_17) {
}
::BareRuby::aot::Pin_1* new_7(::BareRuby::aot::Pin_1* region_18) {
  *region_18 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_4(region_18);
  return region_18;
}
::BareRuby::aot::Object* new_8(::BareRuby::aot::Object* region_19) {
  *region_19 = ::BareRuby::aot::Object{};
  ::BareRuby::aot::initialize_5(region_19);
  return region_19;
}
int32_t said_9(int32_t value_20) {
  ::BareRuby::aot::Object* arg_22{};
  ::BareRuby::aot::Object region_21{};
  return (arg_22 = ::BareRuby::aot::new_8(&region_21), ::BareRuby::aot::said_10(arg_22, value_20));
}
int32_t said_10(::BareRuby::aot::Object* self_23, int32_t value_24) {
  ::BareRuby::Object::show(value_24);
  return value_24;
}
::BareRuby::aot::Pin_1* pin_11(::BareRuby::aot::Object* self_25, ::BareRuby::aot::Pin_1* region_26, bool a_27) {
  if (a_27) {
    return ::BareRuby::aot::new_7(region_26);
  } else {
    return nullptr;
  }
}
int32_t added_12(::BareRuby::aot::Object* self_28, bool a_29) {
  ::BareRuby::aot::Pin_1* self_30{};
  int32_t value_31{};
  int32_t other_32{};
  int32_t value_33{};
  ::BareRuby::aot::Pin_1* receiver_35{};
  int32_t value_38{};
  {
    const std::size_t top_39 = ::BareRuby::exception_top;
    try {
      {
        ::BareRuby::aot::Pin_1 region_34{};
        receiver_35 = ::BareRuby::aot::pin_11(self_28, &region_34, a_29);
        self_30 = receiver_35;
        value_31 = ::BareRuby::aot::said_10(self_28, 2);
        if (!(receiver_35 != nullptr)) ::BareRuby::aot::fail_NoMethodError_3();
        other_32 = ::BareRuby::aot::said_9(9);
        {
          value_33 = value_31;
          return 4;
        }
      }
    } catch (::BareRuby::aot::NoMethodError_2* exception_36) {
      ::BareRuby::Handling handling_37{exception_36};
      value_38 = 5;
      ::BareRuby::exception_top = top_39;
      return value_38;
    }
  }
}
int32_t empty_13(::BareRuby::aot::Object* self_40, bool a_41) {
  ::BareRuby::aot::Pin_1* self_42{};
  int32_t value_43{};
  ::BareRuby::aot::Pin_1* receiver_45{};
  int32_t value_48{};
  {
    const std::size_t top_49 = ::BareRuby::exception_top;
    try {
      {
        ::BareRuby::aot::Pin_1 region_44{};
        receiver_45 = ::BareRuby::aot::pin_11(self_40, &region_44, a_41);
        self_42 = receiver_45;
        value_43 = ::BareRuby::aot::said_10(self_40, 2);
        if (!(receiver_45 != nullptr)) ::BareRuby::aot::fail_NoMethodError_3();
      }
      return 1;
    } catch (::BareRuby::aot::NoMethodError_2* exception_46) {
      ::BareRuby::Handling handling_47{exception_46};
      value_48 = 5;
      ::BareRuby::exception_top = top_49;
      return value_48;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_50{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::added_12(self_50, true));
      ::BareRuby::Object::show(::BareRuby::aot::added_12(self_50, false));
      ::BareRuby::Object::show(::BareRuby::aot::empty_13(self_50, true));
      ::BareRuby::Object::show(::BareRuby::aot::empty_13(self_50, false));
    }
  } catch (...) {
    std::terminate();
  }
}
