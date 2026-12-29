#include <cstdint>
#include "nilable.hpp"
#include "exception.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Boom_1;
struct Object {};
struct Boom_1 {};
void initialize_2(::BareRuby::aot::Boom_1*);
void initialize_2(::BareRuby::aot::Boom_1* self_3) {
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  try {
    {
      ::BareRuby::aot::Object* self_4{&main_object};
      ::BareRuby::aot::Boom_1* region_5 = ::BareRuby::allocate_exception<::BareRuby::aot::Boom_1>();
      ::BareRuby::Object::show(1);
      if (::BareRuby::handled != nullptr) std::terminate();
      ::BareRuby::aot::initialize_2(region_5);
      throw region_5;
    }
  } catch (...) {
    std::terminate();
  }
}
