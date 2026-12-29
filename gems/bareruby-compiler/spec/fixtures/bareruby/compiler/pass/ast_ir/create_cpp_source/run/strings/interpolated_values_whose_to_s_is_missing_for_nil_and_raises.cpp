#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "string.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_20{"number", 6};
const ::BareRuby::String string_31{"a", 1};
const ::BareRuby::String string_35{"b", 1};
const ::BareRuby::String string_40{"no number", 9};
const ::BareRuby::String string_45{"c", 1};
const ::BareRuby::String string_50{"no name", 7};
}

namespace BareRuby::aot {
struct Pin_1;
struct NameError_2;
struct NoMethodError_3;
struct Object {};
struct Pin_1 {};
struct NameError_2 {};
struct NoMethodError_3 {};
[[noreturn]] void fail_NoMethodError_4();
void initialize_5(::BareRuby::aot::Pin_1*);
void initialize_6(::BareRuby::aot::NameError_2*);
void initialize_7(::BareRuby::aot::NoMethodError_3*);
::BareRuby::aot::Pin_1* new_8(::BareRuby::aot::Pin_1*);
::BareRuby::String* to_s_9(int32_t);
[[noreturn]] void to_s_10(::BareRuby::aot::Pin_1*);
::BareRuby::String* step_11(::BareRuby::aot::Object*, ::BareRuby::String*);
void number_12(::BareRuby::aot::Object*, bool);
void pin_13(::BareRuby::aot::Object*);
[[noreturn]] void fail_NoMethodError_4() {
  ::BareRuby::aot::NoMethodError_3* region_14 = ::BareRuby::allocate_exception<::BareRuby::aot::NoMethodError_3>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_7(region_14);
  throw region_14;
}
void initialize_5(::BareRuby::aot::Pin_1* self_15) {
}
void initialize_6(::BareRuby::aot::NameError_2* self_16) {
}
void initialize_7(::BareRuby::aot::NoMethodError_3* self_17) {
}
::BareRuby::aot::Pin_1* new_8(::BareRuby::aot::Pin_1* region_18) {
  *region_18 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_5(region_18);
  return region_18;
}
::BareRuby::String* to_s_9(int32_t self_19) {
  return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_20);
}
[[noreturn]] void to_s_10(::BareRuby::aot::Pin_1* self_21) {
  ::BareRuby::aot::NameError_2* region_22 = ::BareRuby::allocate_exception<::BareRuby::aot::NameError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_6(region_22);
  throw region_22;
}
::BareRuby::String* step_11(::BareRuby::aot::Object* self_23, ::BareRuby::String* text_24) {
  ::BareRuby::Object::show(text_24);
  return text_24;
}
void number_12(::BareRuby::aot::Object* self_25, bool given_26) {
  ::BareRuby::Nilable<int32_t> value_27{};
  ::BareRuby::String* arg_29{};
  ::BareRuby::String* value_30{};
  ::BareRuby::Nilable<int32_t> value_32{};
  ::BareRuby::String* text_33{};
  ::BareRuby::String* value_34{};
  std::array<const ::BareRuby::String*, 3> parts_36{};
  void* bytes_37{};
  {
    const std::size_t top_41 = ::BareRuby::exception_top;
    try {
      ::BareRuby::String region_28{};
      if (given_26) {
        value_27 = ::BareRuby::Nilable<int32_t>{true, 3};
      } else {
        value_27 = ::BareRuby::Nilable<int32_t>{};
      }
      value_30 = ::BareRuby::aot::step_11(self_25, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_31));
      value_32 = value_27;
      text_33 = (value_32.present ? ::BareRuby::aot::to_s_9(value_32.value) : (::BareRuby::aot::fail_NoMethodError_4(), nullptr));
      value_34 = ::BareRuby::aot::step_11(self_25, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_35));
      parts_36 = {value_30, text_33, value_34};
      bytes_37 = __builtin_alloca(::BareRuby::joined_length(parts_36));
      region_28 = ::BareRuby::join(parts_36, bytes_37);
      arg_29 = &region_28;
      ::BareRuby::Object::show(arg_29);
    } catch (::BareRuby::aot::NoMethodError_3* exception_38) {
      ::BareRuby::Handling handling_39{exception_38};
      ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_40));
      ::BareRuby::exception_top = top_41;
    }
  }
}
void pin_13(::BareRuby::aot::Object* self_42) {
  ::BareRuby::String* value_44{};
  ::BareRuby::aot::Pin_1* value_46{};
  ::BareRuby::aot::Pin_1 region_47{};
  {
    const std::size_t top_51 = ::BareRuby::exception_top;
    try {
      ::BareRuby::String region_43{};
      value_44 = ::BareRuby::aot::step_11(self_42, const_cast<::BareRuby::String*>(&::BareRuby::aot::string_45));
      value_46 = ::BareRuby::aot::new_8(&region_47);
      (::BareRuby::aot::to_s_10(value_46), nullptr);
    } catch (::BareRuby::aot::NameError_2* exception_48) {
      ::BareRuby::Handling handling_49{exception_48};
      ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_50));
      ::BareRuby::exception_top = top_51;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_52{&main_object};
      ::BareRuby::aot::number_12(self_52, true);
      ::BareRuby::aot::number_12(self_52, false);
      ::BareRuby::aot::pin_13(self_52);
    }
  } catch (...) {
    std::terminate();
  }
}
