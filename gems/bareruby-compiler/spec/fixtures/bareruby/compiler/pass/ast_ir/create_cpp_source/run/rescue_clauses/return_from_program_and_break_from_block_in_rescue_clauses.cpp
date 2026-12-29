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
      int32_t x_7{};
      ::BareRuby::aot::Object* self_8{};
      {
        self_8 = self_6;
        {
          {
            const std::size_t top_12 = ::BareRuby::exception_top;
            try {
              ::BareRuby::aot::Boom_1* region_9 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
              if (::BareRuby::handled != nullptr) std::terminate();
              ::BareRuby::aot::initialize_2(region_9);
              throw region_9;
            } catch (::BareRuby::aot::Boom_1* e_10) {
              ::BareRuby::Handling handling_11{e_10};
              x_7 = ::BareRuby::aot::code_3(e_10);
              ::BareRuby::exception_top = top_12;
              goto end_1;
            }
          }
        }
      }
      end_1:;
      ::BareRuby::Object::show(x_7);
      {
        const std::size_t top_16 = ::BareRuby::exception_top;
        try {
          ::BareRuby::aot::Boom_1* region_13 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
          if (::BareRuby::handled != nullptr) std::terminate();
          ::BareRuby::aot::initialize_2(region_13);
          throw region_13;
        } catch (::BareRuby::aot::Boom_1* exception_14) {
          ::BareRuby::Handling handling_15{exception_14};
          ::BareRuby::Object::show(5);
          ::BareRuby::exception_top = top_16;
          goto end_2;
        }
      }
    }
    end_2:;
  } catch (...) {
    std::terminate();
  }
}
