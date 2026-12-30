#include <cstdint>
#include "nilable.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Object {};
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_1{&main_object};
    int32_t a_2{};
    float b_3{};
    ::BareRuby::Nilable<int32_t> c_4{};
    a_2 = ::BareRuby::Integer::plus_ovl_int(1, 2);
    b_3 = ::BareRuby::Integer::plus_ovl_float(a_2, 1.5f);
    c_4 = ::BareRuby::Integer::cmp_ovl_float(a_2, b_3);
    ::BareRuby::Object::show(::BareRuby::Integer::plus_ovl_int(a_2, 4), true);
  }
}
