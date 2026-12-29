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
int32_t code_3(::BareRuby::aot::Boom_1*);
[[noreturn]] void failed_4(::BareRuby::aot::Object*);
int32_t initialize_2(::BareRuby::aot::Boom_1* self_5) {
  return (self_5->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
}
int32_t code_3(::BareRuby::aot::Boom_1* self_6) {
  if (self_6->code.present) {
    return self_6->code.value;
  } else {
    return 0;
  }
}
[[noreturn]] void failed_4(::BareRuby::aot::Object* self_7) {
  ::BareRuby::aot::Boom_1* region_8 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
  if (::BareRuby::handled != nullptr) std::terminate();
  ::BareRuby::aot::initialize_2(region_8);
  throw region_8;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_9{&main_object};
      ::BareRuby::aot::Boom_1* e_10{};
      e_10 = nullptr;
      {
        const std::size_t top_13 = ::BareRuby::exception_top;
        try {
          ::BareRuby::aot::failed_4(self_9);
        } catch (::BareRuby::aot::Boom_1* exception_11) {
          ::BareRuby::Handling handling_12{exception_11};
          e_10 = exception_11;
          ::BareRuby::Object::show(::BareRuby::aot::code_3(e_10));
          ::BareRuby::exception_top = top_13;
        }
      }
    }
  } catch (...) {
    std::terminate();
  }
}
