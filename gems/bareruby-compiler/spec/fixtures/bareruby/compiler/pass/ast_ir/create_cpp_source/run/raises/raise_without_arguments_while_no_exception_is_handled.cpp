#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Boom_1;
struct RuntimeError_2;
struct Object {};
struct Boom_1 {};
struct RuntimeError_2 {};
[[noreturn]] void fail_RuntimeError_3();
void initialize_4(::BareRuby::aot::Boom_1*);
void initialize_5(::BareRuby::aot::RuntimeError_2*);
[[noreturn]] void again_6(::BareRuby::aot::Object*);
[[noreturn]] void after_7(::BareRuby::aot::Object*);
[[noreturn]] void fail_RuntimeError_3() {
  ::BareRuby::aot::RuntimeError_2* region_8 = ::BareRuby::allocate_exception<::BareRuby::aot::RuntimeError_2>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_5(region_8);
  throw region_8;
}
void initialize_4(::BareRuby::aot::Boom_1* self_9) {
}
void initialize_5(::BareRuby::aot::RuntimeError_2* self_10) {
}
[[noreturn]] void again_6(::BareRuby::aot::Object* self_11) {
  if (::BareRuby::current == nullptr) ::BareRuby::aot::fail_RuntimeError_3();
  throw;
}
[[noreturn]] void after_7(::BareRuby::aot::Object* self_12) {
  {
    const std::size_t top_16 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::Boom_1* region_13 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
      if (::BareRuby::handled != nullptr) std::terminate();
      ::BareRuby::aot::initialize_4(region_13);
      throw region_13;
    } catch (::BareRuby::aot::Boom_1* exception_14) {
      ::BareRuby::Handling handling_15{exception_14};
      ::BareRuby::Object::show(3);
      ::BareRuby::exception_top = top_16;
    }
  }
  ::BareRuby::aot::again_6(self_12);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_17{&main_object};
      int32_t x_18{};
      {
        const std::size_t top_21 = ::BareRuby::exception_top;
        try {
          ::BareRuby::aot::after_7(self_17);
        } catch (::BareRuby::aot::RuntimeError_2* exception_19) {
          ::BareRuby::Handling handling_20{exception_19};
          x_18 = 4;
          ::BareRuby::exception_top = top_21;
        }
      }
      ::BareRuby::Object::show(x_18);
    }
  } catch (...) {
    std::terminate();
  }
}
