#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t make_1();
int32_t twice_2(int32_t);
void me_3();
void pick_4(int32_t);
bool flag_p_5();
bool pass_6(::BareRuby::aot::Object*, bool);
int32_t make_1() {
  return 1;
}
int32_t twice_2(int32_t n_7) {
  return ::BareRuby::aot::make_1();
}
void me_3() {
}
void pick_4(int32_t n_8) {
}
bool flag_p_5() {
  return true;
}
bool pass_6(::BareRuby::aot::Object* self_9, bool k_10) {
  return k_10;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_11{&main_object};
    int32_t b_12{};
    int32_t d_13{};
    bool e_14{};
    bool f_15{};
    int32_t h_16{};
    int32_t i_17{};
    bool j_18{};
    int32_t k_19{};
    int32_t l_20{};
    bool m_21{};
    {
      int32_t a_22{};
      a_22 = ::BareRuby::aot::make_1();
    }
    b_12 = ::BareRuby::aot::twice_2(3);
    d_13 = ::BareRuby::aot::make_1();
    e_14 = true;
    f_15 = ::BareRuby::aot::flag_p_5();
    ::BareRuby::aot::pick_4(b_12);
    h_16 = 1;
    i_17 = (::BareRuby::aot::me_3(), ::BareRuby::aot::make_1());
    j_18 = ::BareRuby::aot::pass_6(self_11, e_14);
    if (e_14) {
      k_19 = 1;
    } else {
      k_19 = 2;
    }
    ::BareRuby::aot::me_3();
    l_20 = 5;
    if (e_14) {
      m_21 = true;
    } else {
      m_21 = false;
    }
  }
}
