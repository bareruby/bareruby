#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_1{&main_object};
    int32_t a_2{};
    float b_3{};
    bool c_4{};
    bool d_5{};
    int32_t e_6{};
    int64_t f_7{};
    a_2 = 1;
    b_3 = 2.5f;
    c_4 = true;
    d_5 = false;
    e_6 = a_2;
    f_7 = 3000000000;
  }
}
