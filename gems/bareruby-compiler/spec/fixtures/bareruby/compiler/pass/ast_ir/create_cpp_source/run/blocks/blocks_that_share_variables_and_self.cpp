#include <cstdint>
#include "nilable.hpp"
#include "proc.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Counter_1;
struct Environment_2;
struct Environment_3;
struct Environment_4;
struct Object {};
struct Counter_1 {};
struct Environment_2 {
  int32_t t_15{};
};
struct Environment_3 {
  ::BareRuby::aot::Counter_1* self_16{};
  int32_t m_17{};
};
struct Environment_4 {
  int32_t x_18{};
  ::BareRuby::aot::Environment_3* outer{};
};
void initialize_5(::BareRuby::aot::Counter_1*);
::BareRuby::aot::Counter_1* new_6(::BareRuby::aot::Counter_1*);
int32_t one_7(::BareRuby::aot::Counter_1*, int32_t, ::BareRuby::Proc);
int32_t two_8(::BareRuby::aot::Counter_1*, int32_t, ::BareRuby::Proc);
int32_t three_9(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t scaled_10(::BareRuby::aot::Counter_1*, int32_t);
int32_t add_11(::BareRuby::aot::Counter_1*, int32_t);
int32_t block_12(::BareRuby::aot::Environment_3*, int32_t);
int32_t block_13(::BareRuby::aot::Environment_4*, int32_t);
int32_t block_14(::BareRuby::aot::Environment_2*, int32_t);
void initialize_5(::BareRuby::aot::Counter_1* self_19) {
}
::BareRuby::aot::Counter_1* new_6(::BareRuby::aot::Counter_1* region_20) {
  *region_20 = ::BareRuby::aot::Counter_1{};
  ::BareRuby::aot::initialize_5(region_20);
  return region_20;
}
int32_t one_7(::BareRuby::aot::Counter_1* self_21, int32_t n_22, ::BareRuby::Proc block_23) {
  return ::BareRuby::aot::block_12(static_cast<::BareRuby::aot::Environment_3*>(block_23.environment), n_22);
}
int32_t two_8(::BareRuby::aot::Counter_1* self_24, int32_t n_25, ::BareRuby::Proc block_26) {
  return ::BareRuby::aot::block_13(static_cast<::BareRuby::aot::Environment_4*>(block_26.environment), n_25);
}
int32_t three_9(::BareRuby::aot::Object* self_27, int32_t n_28, ::BareRuby::Proc block_29) {
  return ::BareRuby::aot::block_14(static_cast<::BareRuby::aot::Environment_2*>(block_29.environment), n_28);
}
int32_t scaled_10(::BareRuby::aot::Counter_1* self_30, int32_t v_31) {
  return ::BareRuby::Integer::plus(v_31, 10);
}
int32_t add_11(::BareRuby::aot::Counter_1* self_32, int32_t m_33) {
  ::BareRuby::aot::Environment_3 region_34{};
  region_34 = ::BareRuby::aot::Environment_3{};
  region_34.self_16 = self_32;
  region_34.m_17 = m_33;
  ::BareRuby::aot::one_7(self_32, 1, ::BareRuby::Proc{1, &region_34});
  return region_34.m_17;
}
int32_t block_12(::BareRuby::aot::Environment_3* environment_35, int32_t x_36) {
  int32_t arg_38{};
  int32_t arg_39{};
  ::BareRuby::aot::Environment_4 region_37{};
  region_37 = ::BareRuby::aot::Environment_4{};
  region_37.x_18 = x_36;
  region_37.outer = environment_35;
  environment_35->m_17 = (arg_38 = environment_35->m_17, arg_39 = region_37.x_18, ::BareRuby::Integer::plus(arg_38, arg_39));
  return ::BareRuby::aot::two_8(environment_35->self_16, 2, ::BareRuby::Proc{2, &region_37});
}
int32_t block_13(::BareRuby::aot::Environment_4* environment_40, int32_t y_41) {
  int32_t arg_42{};
  int32_t arg_43{};
  int32_t arg_44{};
  int32_t arg_45{};
  environment_40->outer->m_17 = (arg_42 = environment_40->outer->m_17, arg_45 = ::BareRuby::aot::scaled_10(environment_40->outer->self_16, (arg_43 = environment_40->x_18, arg_44 = y_41, ::BareRuby::Integer::plus(arg_43, arg_44))), ::BareRuby::Integer::plus(arg_42, arg_45));
  return environment_40->outer->m_17;
}
int32_t block_14(::BareRuby::aot::Environment_2* environment_46, int32_t x_47) {
  int32_t arg_48{};
  int32_t arg_49{};
  environment_46->t_15 = (arg_48 = environment_46->t_15, arg_49 = x_47, ::BareRuby::Integer::plus(arg_48, arg_49));
  return environment_46->t_15;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_50{&main_object};
    int32_t i_51{};
    ::BareRuby::aot::Counter_1 region_53{};
    ::BareRuby::aot::Environment_2 region_52{};
    region_52 = ::BareRuby::aot::Environment_2{};
    region_52.t_15 = 5;
    i_51 = 0;
    while (::BareRuby::Integer::less(i_51, 2)) {
      ::BareRuby::Kernel::show(::BareRuby::aot::three_9(self_50, i_51, ::BareRuby::Proc{3, &region_52}));
      i_51 = ::BareRuby::Integer::plus(i_51, 1);
    }
    ::BareRuby::Kernel::show(region_52.t_15);
    ::BareRuby::Kernel::show(::BareRuby::aot::add_11(::BareRuby::aot::new_6(&region_53), 4));
  }
}
