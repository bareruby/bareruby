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
    int32_t b_3{};
    int32_t c_4{};
    int32_t d_5{};
    int32_t arg_6{};
    int32_t arg_7{};
    a_2 = 1;
    b_3 = ::BareRuby::Integer::zero();
    c_4 = (::BareRuby::Integer::next(a_2), ::BareRuby::Integer::zero());
    d_5 = (::BareRuby::Integer::next(a_2), arg_6 = ::BareRuby::Integer::next(a_2), ::BareRuby::Integer::pick(arg_6));
    (::BareRuby::Integer::next(a_2), arg_7 = ::BareRuby::Integer::next(b_3), ::BareRuby::Integer::pick(arg_7));
  }
}
