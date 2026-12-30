#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Explicit_1;
struct Object {};
struct Explicit_1 {
  float n{};
  int32_t m{};
};
::BareRuby::aot::Explicit_1* new_2(::BareRuby::aot::Explicit_1*, int32_t, float);
float initialize_3(::BareRuby::aot::Explicit_1*, float);
int32_t size_4(::BareRuby::aot::Explicit_1*, int32_t, int32_t);
int32_t size_5(::BareRuby::aot::Explicit_1*);
int32_t size_6(::BareRuby::aot::Explicit_1*, int32_t, int32_t);
int32_t initialize_7(::BareRuby::aot::Explicit_1*, int32_t, float);
int32_t size_8(::BareRuby::aot::Explicit_1*, int32_t, int32_t);
::BareRuby::aot::Explicit_1* new_2(::BareRuby::aot::Explicit_1* region_9, int32_t forwarded_10, float forwarded_11) {
  *region_9 = ::BareRuby::aot::Explicit_1{};
  ::BareRuby::aot::initialize_7(region_9, forwarded_10, forwarded_11);
  return region_9;
}
float initialize_3(::BareRuby::aot::Explicit_1* self_12, float n_13) {
  return (self_12->n = n_13);
}
int32_t size_4(::BareRuby::aot::Explicit_1* self_14, int32_t a_15, int32_t k_16) {
  return a_15;
}
int32_t size_5(::BareRuby::aot::Explicit_1* self_17) {
  int32_t a_18{};
  int32_t k_19{};
  k_19 = 3;
  a_18 = 2;
  a_18 = 4;
  return ::BareRuby::aot::size_4(self_17, a_18, k_19);
}
int32_t size_6(::BareRuby::aot::Explicit_1* self_20, int32_t a_21, int32_t k_22) {
  return ::BareRuby::aot::size_5(self_20);
}
int32_t initialize_7(::BareRuby::aot::Explicit_1* self_23, int32_t n_24, float m_25) {
  ::BareRuby::aot::initialize_3(self_23, m_25);
  return (self_23->m = n_24);
}
int32_t size_8(::BareRuby::aot::Explicit_1* self_26, int32_t a_27, int32_t k_28) {
  return ::BareRuby::aot::size_6(self_26, k_28, a_27);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_29{&main_object};
    int32_t x_30{};
    ::BareRuby::aot::Explicit_1 region_31{};
    x_30 = ::BareRuby::aot::size_8(::BareRuby::aot::new_2(&region_31, 1, 2.5f), 5, 6);
  }
}
