#include <cstdint>
#include "nilable.hpp"

namespace BareRuby::aot {
struct Explicit_1;
struct Object {};
struct Explicit_1 {
  ::BareRuby::Nilable<float> n{};
  ::BareRuby::Nilable<int32_t> m{};
};
::BareRuby::aot::Explicit_1* new_2(::BareRuby::aot::Explicit_1*, int32_t, float);
float initialize_3(::BareRuby::aot::Explicit_1*, float);
int32_t size_4(::BareRuby::aot::Explicit_1*, int32_t, int32_t);
int32_t size_5(::BareRuby::aot::Explicit_1*);
int32_t size_6(::BareRuby::aot::Explicit_1*, int32_t, int32_t);
int32_t initialize_7(::BareRuby::aot::Explicit_1*, int32_t, float);
int32_t size_8(::BareRuby::aot::Explicit_1*, int32_t, int32_t);
::BareRuby::aot::Explicit_1* new_2(::BareRuby::aot::Explicit_1* region_9, int32_t forwarded_10, float forwarded_11) {
  int32_t arg_12{};
  float arg_13{};
  arg_12 = forwarded_10;
  arg_13 = forwarded_11;
  *region_9 = ::BareRuby::aot::Explicit_1{};
  ::BareRuby::aot::initialize_7(region_9, arg_12, arg_13);
  return region_9;
}
float initialize_3(::BareRuby::aot::Explicit_1* self_14, float n_15) {
  return (self_14->n = ::BareRuby::Nilable<float>{true, n_15}).value;
}
int32_t size_4(::BareRuby::aot::Explicit_1* self_16, int32_t a_17, int32_t k_18) {
  return a_17;
}
int32_t size_5(::BareRuby::aot::Explicit_1* self_19) {
  int32_t a_20{};
  int32_t k_21{};
  int32_t arg_22{};
  int32_t arg_23{};
  k_21 = 3;
  a_20 = 2;
  a_20 = 4;
  return (arg_22 = a_20, arg_23 = k_21, ::BareRuby::aot::size_4(self_19, arg_22, arg_23));
}
int32_t size_6(::BareRuby::aot::Explicit_1* self_24, int32_t a_25, int32_t k_26) {
  return ::BareRuby::aot::size_5(self_24);
}
int32_t initialize_7(::BareRuby::aot::Explicit_1* self_27, int32_t n_28, float m_29) {
  ::BareRuby::aot::initialize_3(self_27, m_29);
  return (self_27->m = ::BareRuby::Nilable<int32_t>{true, n_28}).value;
}
int32_t size_8(::BareRuby::aot::Explicit_1* self_30, int32_t a_31, int32_t k_32) {
  int32_t arg_33{};
  int32_t arg_34{};
  return (arg_33 = k_32, arg_34 = a_31, ::BareRuby::aot::size_6(self_30, arg_33, arg_34));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_35{&main_object};
    int32_t x_36{};
    ::BareRuby::aot::Explicit_1 region_37{};
    x_36 = ::BareRuby::aot::size_8(::BareRuby::aot::new_2(&region_37, 1, 2.5f), 5, 6);
  }
}
