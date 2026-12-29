#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "string.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
const ::BareRuby::String string_13{"none", 4};
const ::BareRuby::String string_26{"no text", 7};
}

namespace BareRuby::aot {
struct Pin_1;
struct ArgumentError_2;
struct Object {};
struct Pin_1 {};
struct ArgumentError_2 {};
[[noreturn]] void fail_ArgumentError_3();
void initialize_4(::BareRuby::aot::Pin_1*);
void initialize_5(::BareRuby::aot::ArgumentError_2*);
::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1*);
::BareRuby::String* to_s_7();
void pin_8(::BareRuby::aot::Object*, bool);
[[noreturn]] void fail_ArgumentError_3() {
  ::BareRuby::aot::ArgumentError_2* region_9 = ::BareRuby::allocate_exception<::BareRuby::aot::ArgumentError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_5(region_9);
  throw region_9;
}
void initialize_4(::BareRuby::aot::Pin_1* self_10) {
}
void initialize_5(::BareRuby::aot::ArgumentError_2* self_11) {
}
::BareRuby::aot::Pin_1* new_6(::BareRuby::aot::Pin_1* region_12) {
  *region_12 = ::BareRuby::aot::Pin_1{};
  ::BareRuby::aot::initialize_4(region_12);
  return region_12;
}
::BareRuby::String* to_s_7() {
  return const_cast<::BareRuby::String*>(&::BareRuby::aot::string_13);
}
void pin_8(::BareRuby::aot::Object* self_14, bool given_15) {
  ::BareRuby::aot::Pin_1* value_16{};
  ::BareRuby::String* arg_19{};
  ::BareRuby::aot::Pin_1* value_20{};
  ::BareRuby::String* text_21{};
  std::array<const ::BareRuby::String*, 1> parts_22{};
  void* bytes_23{};
  {
    const std::size_t top_27 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Pin_1 region_17{};
      ::BareRuby::String region_18{};
      if (given_15) {
        value_16 = ::BareRuby::aot::new_6(&region_17);
      } else {
        value_16 = nullptr;
      }
      value_20 = value_16;
      text_21 = (value_20 != nullptr ? (::BareRuby::aot::fail_ArgumentError_3(), nullptr) : ::BareRuby::aot::to_s_7());
      parts_22 = {text_21};
      bytes_23 = __builtin_alloca(::BareRuby::joined_length(parts_22));
      region_18 = ::BareRuby::join(parts_22, bytes_23);
      arg_19 = &region_18;
      ::BareRuby::Object::show(arg_19);
    } catch (::BareRuby::aot::ArgumentError_2* exception_24) {
      ::BareRuby::Handling handling_25{exception_24};
      ::BareRuby::Object::show(const_cast<::BareRuby::String*>(&::BareRuby::aot::string_26));
      ::BareRuby::exception_top = top_27;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_28{&main_object};
      ::BareRuby::aot::pin_8(self_28, false);
      ::BareRuby::aot::pin_8(self_28, true);
    }
  } catch (...) {
    std::terminate();
  }
}
