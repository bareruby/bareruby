#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Boom_1;
struct Object {};
struct Boom_1 {};
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_2{&main_object};
      int32_t a_3{};
      {
        const std::size_t top_6 = ::BareRuby::exception_top;
        try {
          a_3 = ::BareRuby::Object::risky(1);
        } catch (::BareRuby::aot::Boom_1* exception_4) {
          ::BareRuby::Handling handling_5{exception_4};
          a_3 = 2;
          ::BareRuby::exception_top = top_6;
        }
      }
    }
  } catch (...) {
    std::terminate();
  }
}
