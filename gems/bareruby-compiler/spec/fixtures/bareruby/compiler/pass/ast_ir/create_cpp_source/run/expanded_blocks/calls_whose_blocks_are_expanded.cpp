#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t helper_1(::BareRuby::aot::Object*, int32_t);
int32_t run_2(::BareRuby::aot::Object*, int32_t);
bool inner_3(::BareRuby::aot::Object*, bool);
int32_t helper_1(::BareRuby::aot::Object* self_4, int32_t n_5) {
  return n_5;
}
int32_t run_2(::BareRuby::aot::Object* self_6, int32_t n_7) {
  int32_t x_8{};
  ::BareRuby::aot::Object* self_9{};
  int32_t m_10{};
  int32_t m_11{};
  ::BareRuby::aot::Object* self_12{};
  ::BareRuby::aot::Object* self_13{};
  {
    self_9 = self_6;
    ::BareRuby::aot::helper_1(self_9, 3);
    {
      m_10 = 1;
      ::BareRuby::aot::helper_1(self_6, m_10);
    }
    {
      m_11 = 2;
      ::BareRuby::aot::helper_1(self_6, m_11);
    }
  }
  {
    self_12 = self_6;
    {
      ::BareRuby::aot::helper_1(self_6, n_7);
      x_8 = 4;
    }
  }
  {
    self_13 = self_6;
    {
      return x_8;
    }
  }
}
bool inner_3(::BareRuby::aot::Object* self_14, bool c_15) {
  ::BareRuby::aot::Object* self_16{};
  {
    self_16 = self_14;
    {
      return c_15;
    }
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_17{&main_object};
    ::BareRuby::aot::Object* self_18{};
    int32_t m_19{};
    int32_t m_20{};
    ::BareRuby::aot::run_2(self_17, 5);
    ::BareRuby::aot::inner_3(self_17, true);
    {
      self_18 = self_17;
      ::BareRuby::aot::helper_1(self_18, 3);
      {
        m_19 = 1;
        ::BareRuby::aot::helper_1(self_17, m_19);
      }
      {
        m_20 = 2;
        ::BareRuby::aot::helper_1(self_17, m_20);
      }
    }
  }
}
