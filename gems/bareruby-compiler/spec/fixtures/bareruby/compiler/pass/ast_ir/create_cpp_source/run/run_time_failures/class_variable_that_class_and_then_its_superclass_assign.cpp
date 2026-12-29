#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Pin_1;
struct Base_2;
struct RuntimeError_3;
struct NameError_4;
struct Object {};
struct Pin_1 {};
struct Base_2 {};
struct RuntimeError_3 {};
struct NameError_4 {};
int32_t level_21{};
bool level_21_initialized{};
int32_t level_22{};
bool level_22_initialized{};
[[noreturn]] void fail_RuntimeError_5();
[[noreturn]] void fail_NameError_6();
void initialize_7(::BareRuby::aot::Pin_1*);
void initialize_8(::BareRuby::aot::Base_2*);
void initialize_9(::BareRuby::aot::NameError_4*);
void initialize_10(::BareRuby::aot::RuntimeError_3*);
::BareRuby::aot::Pin_1* new_11(::BareRuby::aot::Pin_1*);
::BareRuby::aot::Base_2* new_12(::BareRuby::aot::Base_2*);
int32_t put_13(::BareRuby::aot::Base_2*, int32_t);
int32_t level_14(::BareRuby::aot::Pin_1*);
int32_t write_15(::BareRuby::aot::Pin_1*, int32_t);
int32_t fill_16(::BareRuby::aot::Pin_1*);
int32_t said_17(::BareRuby::aot::Object*, int32_t);
int32_t read_18(::BareRuby::aot::Object*);
int32_t written_19(::BareRuby::aot::Object*, int32_t);
int32_t filled_20(::BareRuby::aot::Object*);
[[noreturn]] void fail_RuntimeError_5() {
  ::BareRuby::aot::RuntimeError_3* region_23 = ::BareRuby::allocate_exception<::BareRuby::aot::RuntimeError_3>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_10(region_23);
  throw region_23;
}
[[noreturn]] void fail_NameError_6() {
  ::BareRuby::aot::NameError_4* region_24 = ::BareRuby::allocate_exception<::BareRuby::aot::NameError_4>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_9(region_24);
  throw region_24;
}
void initialize_7(::BareRuby::aot::Pin_1* self_25) {
}
void initialize_8(::BareRuby::aot::Base_2* self_26) {
}
void initialize_9(::BareRuby::aot::NameError_4* self_27) {
}
void initialize_10(::BareRuby::aot::RuntimeError_3* self_28) {
}
::BareRuby::aot::Pin_1* new_11(::BareRuby::aot::Pin_1* region_29) {
  *region_29 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_7(region_29);
  return region_29;
}
::BareRuby::aot::Base_2* new_12(::BareRuby::aot::Base_2* region_30) {
  *region_30 = ::BareRuby::aot::Base_2{};
  ::BareRuby::aot::initialize_8(region_30);
  return region_30;
}
int32_t put_13(::BareRuby::aot::Base_2* self_31, int32_t value_32) {
  return (level_21 = value_32, level_21_initialized = true, level_21);
}
int32_t level_14(::BareRuby::aot::Pin_1* self_33) {
  return (level_22_initialized ? (level_21_initialized ? (::BareRuby::aot::fail_RuntimeError_5(), int32_t{}) : level_22) : (level_21_initialized ? level_21 : (::BareRuby::aot::fail_NameError_6(), int32_t{})));
}
int32_t write_15(::BareRuby::aot::Pin_1* self_34, int32_t value_35) {
  int32_t assigned_36{};
  return (assigned_36 = value_35, (!(level_22_initialized && level_21_initialized) ? static_cast<void>(0) : ::BareRuby::aot::fail_RuntimeError_5()), (level_21_initialized ? static_cast<void>(level_21 = assigned_36) : static_cast<void>((level_22 = assigned_36, level_22_initialized = true))), assigned_36);
}
int32_t fill_16(::BareRuby::aot::Pin_1* self_37) {
  int32_t assigned_38{};
  if (level_22_initialized && level_21_initialized) ::BareRuby::aot::fail_RuntimeError_5();
  if ((level_22_initialized ? true : level_21_initialized)) {
    return (level_22_initialized ? level_22 : level_21);
  } else {
    assigned_38 = 4;
    if (level_22_initialized && level_21_initialized) ::BareRuby::aot::fail_RuntimeError_5();
    if (level_21_initialized) {
      level_21 = assigned_38;
    } else {
      level_22 = assigned_38;
      level_22_initialized = true;
    }
    return assigned_38;
  }
}
int32_t said_17(::BareRuby::aot::Object* self_39, int32_t value_40) {
  ::BareRuby::Object::show(value_40);
  return value_40;
}
int32_t read_18(::BareRuby::aot::Object* self_41) {
  int32_t value_45{};
  {
    const std::size_t top_46 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Pin_1 region_42{};
      return ::BareRuby::aot::level_14(::BareRuby::aot::new_11(&region_42));
    } catch (::BareRuby::aot::RuntimeError_3* exception_43) {
      ::BareRuby::Handling handling_44{exception_43};
      value_45 = 5;
      ::BareRuby::exception_top = top_46;
      return value_45;
    }
  }
}
int32_t written_19(::BareRuby::aot::Object* self_47, int32_t value_48) {
  ::BareRuby::aot::Pin_1* arg_50{};
  int32_t arg_51{};
  int32_t value_54{};
  {
    const std::size_t top_55 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Pin_1 region_49{};
      return (arg_50 = ::BareRuby::aot::new_11(&region_49), arg_51 = ::BareRuby::aot::said_17(self_47, value_48), ::BareRuby::aot::write_15(arg_50, arg_51));
    } catch (::BareRuby::aot::RuntimeError_3* exception_52) {
      ::BareRuby::Handling handling_53{exception_52};
      value_54 = 6;
      ::BareRuby::exception_top = top_55;
      return value_54;
    }
  }
}
int32_t filled_20(::BareRuby::aot::Object* self_56) {
  int32_t value_60{};
  {
    const std::size_t top_61 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Pin_1 region_57{};
      return ::BareRuby::aot::fill_16(::BareRuby::aot::new_11(&region_57));
    } catch (::BareRuby::aot::RuntimeError_3* exception_58) {
      ::BareRuby::Handling handling_59{exception_58};
      value_60 = 7;
      ::BareRuby::exception_top = top_61;
      return value_60;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_62{&main_object};
      ::BareRuby::aot::Base_2 region_63{};
      ::BareRuby::Object::show(::BareRuby::aot::written_19(self_62, 1));
      ::BareRuby::aot::put_13(::BareRuby::aot::new_12(&region_63), 2);
      ::BareRuby::Object::show(2);
      ::BareRuby::Object::show(::BareRuby::aot::read_18(self_62));
      ::BareRuby::Object::show(::BareRuby::aot::written_19(self_62, 3));
      ::BareRuby::Object::show(::BareRuby::aot::filled_20(self_62));
    }
  } catch (...) {
    std::terminate();
  }
}
