#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_1{&main_object};
    ::BareRuby::Nilable<int32_t> f_2{};
    int32_t g_3{};
    ::BareRuby::Nilable<float> h_4{};
    float i_5{};
    uint8_t m_6{2};
    bool n_7{};
    f_2 = ::BareRuby::Nilable<int32_t>{};
    f_2 = ::BareRuby::Nilable<int32_t>{true, 3};
    g_3 = f_2.value;
    f_2 = ::BareRuby::Nilable<int32_t>{};
    h_4 = ::BareRuby::Nilable<float>{};
    h_4 = ::BareRuby::Nilable<float>{true, 1.5f};
    i_5 = h_4.value;
    m_6 = 2;
    m_6 = static_cast<uint8_t>(false);
    n_7 = (m_6 == 1);
    m_6 = static_cast<uint8_t>(true);
  }
}
