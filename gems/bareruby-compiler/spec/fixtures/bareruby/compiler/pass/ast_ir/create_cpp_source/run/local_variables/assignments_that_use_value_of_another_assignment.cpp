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
    int32_t h_3{};
    ::BareRuby::Nilable<int32_t> f_4{};
    int32_t g_5{};
    ::BareRuby::Nilable<int32_t> m_6{};
    uint8_t b_7{2};
    bool c_8{};
    a_2 = 1;
    h_3 = (a_2 = 4);
    f_4 = ::BareRuby::Nilable<int32_t>{};
    g_5 = (f_4 = ::BareRuby::Nilable<int32_t>{true, 5}).value;
    f_4 = ::BareRuby::Nilable<int32_t>{};
    f_4 = ::BareRuby::Nilable<int32_t>{true, (a_2 = 6)};
    m_6 = ::BareRuby::Nilable<int32_t>{true, 1};
    m_6 = ((f_4 = ::BareRuby::Nilable<int32_t>{}), ::BareRuby::Nilable<int32_t>{});
    b_7 = 2;
    c_8 = ((b_7 = static_cast<uint8_t>(true)) == 1);
  }
}
