#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Boom_1;
struct Object {};
struct Boom_1 {
  ::BareRuby::Nilable<int32_t> code{};
};
int32_t initialize_2(::BareRuby::aot::Boom_1*);
[[noreturn]] void failed_3(::BareRuby::aot::Object*);
void returned_4(::BareRuby::aot::Object*);
void ended_5(::BareRuby::aot::Object*);
int32_t initialize_2(::BareRuby::aot::Boom_1* self_6) {
  return (self_6->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
}
[[noreturn]] void failed_3(::BareRuby::aot::Object* self_7) {
  ::BareRuby::aot::Boom_1* region_8 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_2(region_8);
  throw region_8;
}
void returned_4(::BareRuby::aot::Object* self_9) {
  {
    const std::size_t top_12 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::failed_3(self_9);
    } catch (::BareRuby::aot::Boom_1* exception_10) {
      ::BareRuby::Handling handling_11{exception_10};
      ::BareRuby::exception_top = top_12;
      return;
    }
  }
}
void ended_5(::BareRuby::aot::Object* self_13) {
  {
    const std::size_t top_16 = ::BareRuby::exception_top;
    try {
      ::BareRuby::aot::failed_3(self_13);
    } catch (::BareRuby::aot::Boom_1* exception_14) {
      ::BareRuby::Handling handling_15{exception_14};
      ::BareRuby::exception_top = top_16;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_17{&main_object};
      ::BareRuby::aot::returned_4(self_17);
      ::BareRuby::aot::ended_5(self_17);
      ::BareRuby::Object::show(1);
    }
  } catch (...) {
    std::terminate();
  }
}
