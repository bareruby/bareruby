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
int32_t initialize_2(::BareRuby::aot::Boom_1* self_4) {
  return (self_4->code = ::BareRuby::Nilable<int32_t>{true, 4}).value;
}
int32_t code_3(::BareRuby::aot::Boom_1* self_5) {
  if (self_5->code.present) {
    return self_5->code.value;
  } else {
    return 0;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_6{&main_object};
      {
        const std::size_t top_10 = ::BareRuby::exception_top;
        try {
          ::BareRuby::aot::Boom_1* region_7 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_2(region_7);
          throw region_7;
        } catch (::BareRuby::aot::Boom_1* e_8) {
          ::BareRuby::Handling handling_9{e_8};
          ::BareRuby::Object::show(::BareRuby::aot::code_3(e_8));
          ::BareRuby::exception_top = top_10;
        }
      }
      ::BareRuby::Object::show(5);
    }
  } catch (...) {
    std::terminate();
  }
}
