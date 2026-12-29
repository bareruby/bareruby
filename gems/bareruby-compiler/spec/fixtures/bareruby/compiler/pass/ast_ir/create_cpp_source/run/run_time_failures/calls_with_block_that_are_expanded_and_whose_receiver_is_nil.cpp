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
  int32_t arg_23{};
  ::BareRuby::aot::Object region_21{};
  return (arg_22 = ::BareRuby::aot::new_8(&region_21), arg_23 = value_20, ::BareRuby::aot::said_10(arg_22, arg_23));
}
int32_t said_10(::BareRuby::aot::Object* self_24, int32_t value_25) {
  ::BareRuby::Object::show(value_25);
  return value_25;
}
::BareRuby::aot::Pin_1* pin_11(::BareRuby::aot::Object* self_26, ::BareRuby::aot::Pin_1* region_27, bool a_28) {
  if (a_28) {
    return ::BareRuby::aot::new_7(region_27);
  } else {
    return nullptr;
  }
}
int32_t added_12(::BareRuby::aot::Object* self_29, bool a_30) {
  ::BareRuby::aot::Pin_1* self_31{};
  int32_t value_32{};
  int32_t other_33{};
  int32_t value_34{};
  ::BareRuby::aot::Pin_1* receiver_36{};
  int32_t value_39{};
  {
    const std::size_t top_40 = ::BareRuby::exception_top;
    try {
      {
        ::BareRuby::aot::Pin_1 region_35{};
        receiver_36 = ::BareRuby::aot::pin_11(self_29, &region_35, a_30);
        self_31 = receiver_36;
        value_32 = ::BareRuby::aot::said_10(self_29, 2);
        if (!(receiver_36 != nullptr)) ::BareRuby::aot::fail_NoMethodError_3();
        other_33 = ::BareRuby::aot::said_9(9);
        {
          value_34 = value_32;
          return 4;
        }
      }
    } catch (::BareRuby::aot::NoMethodError_2* exception_37) {
      ::BareRuby::Handling handling_38{exception_37};
      value_39 = 5;
      ::BareRuby::exception_top = top_40;
      return value_39;
    }
  }
}
int32_t empty_13(::BareRuby::aot::Object* self_41, bool a_42) {
  ::BareRuby::aot::Pin_1* self_43{};
  int32_t value_44{};
  ::BareRuby::aot::Pin_1* receiver_46{};
  int32_t value_49{};
  {
    const std::size_t top_50 = ::BareRuby::exception_top;
    try {
      {
        ::BareRuby::aot::Pin_1 region_45{};
        receiver_46 = ::BareRuby::aot::pin_11(self_41, &region_45, a_42);
        self_43 = receiver_46;
        value_44 = ::BareRuby::aot::said_10(self_41, 2);
        if (!(receiver_46 != nullptr)) ::BareRuby::aot::fail_NoMethodError_3();
      }
      return 1;
    } catch (::BareRuby::aot::NoMethodError_2* exception_47) {
      ::BareRuby::Handling handling_48{exception_47};
      value_49 = 5;
      ::BareRuby::exception_top = top_50;
      return value_49;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_51{&main_object};
      ::BareRuby::Object::show(::BareRuby::aot::added_12(self_51, true));
      ::BareRuby::Object::show(::BareRuby::aot::added_12(self_51, false));
      ::BareRuby::Object::show(::BareRuby::aot::empty_13(self_51, true));
      ::BareRuby::Object::show(::BareRuby::aot::empty_13(self_51, false));
    }
  } catch (...) {
    std::terminate();
  }
}
