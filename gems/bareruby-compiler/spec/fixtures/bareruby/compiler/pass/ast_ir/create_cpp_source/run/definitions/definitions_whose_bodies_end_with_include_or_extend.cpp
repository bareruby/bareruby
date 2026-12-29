#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
::BareRuby::Nilable<int32_t> a_1{};
::BareRuby::Nilable<int32_t> b_2{};
::BareRuby::Nilable<int32_t> c_3{};
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_4{&main_object};
    int32_t d_5{};
    ::BareRuby::aot::a_1 = ::BareRuby::Nilable<int32_t>{true, 6};
    {
      3;
      ::BareRuby::aot::a_1 = ::BareRuby::Nilable<int32_t>{};
    }
    ::BareRuby::aot::b_2 = ::BareRuby::Nilable<int32_t>{true, 7};
    {
      3;
      ::BareRuby::aot::b_2 = ::BareRuby::Nilable<int32_t>{};
    }
    ::BareRuby::aot::c_3 = ::BareRuby::Nilable<int32_t>{true, 8};
    {
      3;
      ::BareRuby::aot::c_3 = ::BareRuby::Nilable<int32_t>{};
    }
    {
      true;
    }
    d_5 = 2;
  }
}
