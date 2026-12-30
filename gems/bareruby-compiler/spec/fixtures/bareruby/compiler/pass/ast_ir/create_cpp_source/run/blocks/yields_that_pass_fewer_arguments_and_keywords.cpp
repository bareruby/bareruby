#include <cstdint>
#include "nilable.hpp"
#include "proc.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Environment_1;
struct Environment_2;
struct Object {};
struct Environment_1 {
  ::BareRuby::aot::Object* self_14{};
};
struct Environment_2 {
  int32_t b_15{};
};
int32_t one_3(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t two_4(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t three_5(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t pair_6(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t keys_7(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t block_8(int32_t);
int32_t block_9(int32_t, int32_t, ::BareRuby::Nilable<int32_t>);
int32_t block_10(::BareRuby::aot::Environment_1*, int32_t);
int32_t block_11(::BareRuby::aot::Environment_2*, int32_t);
int32_t block_12(int32_t, int32_t);
int32_t block_13(int32_t, int32_t);
int32_t one_3(::BareRuby::aot::Object* self_16, int32_t n_17, ::BareRuby::Proc block_18) {
  int32_t arg_19{};
  int32_t arg_20{};
  return (arg_19 = ::BareRuby::aot::block_8(n_17), arg_20 = ::BareRuby::aot::block_9(n_17, 2, ::BareRuby::Nilable<int32_t>{true, 3}), ::BareRuby::Integer::plus(arg_19, arg_20));
}
int32_t two_4(::BareRuby::aot::Object* self_21, int32_t n_22, ::BareRuby::Proc block_23) {
  return ::BareRuby::aot::block_10(static_cast<::BareRuby::aot::Environment_1*>(block_23.environment), n_22);
}
int32_t three_5(::BareRuby::aot::Object* self_24, int32_t n_25, ::BareRuby::Proc block_26) {
  return ::BareRuby::aot::block_11(static_cast<::BareRuby::aot::Environment_2*>(block_26.environment), n_25);
}
int32_t pair_6(::BareRuby::aot::Object* self_27, int32_t n_28, ::BareRuby::Proc block_29) {
  int32_t arg_30{};
  return (arg_30 = ::BareRuby::Integer::plus(n_28, 1), ::BareRuby::aot::block_12(n_28, arg_30));
}
int32_t keys_7(::BareRuby::aot::Object* self_31, int32_t n_32, ::BareRuby::Proc block_33) {
  int32_t arg_34{};
  return (arg_34 = ::BareRuby::Integer::plus(n_32, 1), ::BareRuby::aot::block_13(n_32, arg_34));
}
int32_t block_8(int32_t a_35) {
  int32_t b_36{};
  ::BareRuby::Nilable<int32_t> c_37{};
  b_36 = ::BareRuby::Integer::plus(a_35, 10);
  if (c_37.present) {
    return 100;
  } else {
    return ::BareRuby::Integer::plus(a_35, b_36);
  }
}
int32_t block_9(int32_t a_38, int32_t b_39, ::BareRuby::Nilable<int32_t> c_40) {
  if (c_40.present) {
    return 100;
  } else {
    return ::BareRuby::Integer::plus(a_38, b_39);
  }
}
int32_t block_10(::BareRuby::aot::Environment_1* environment_41, int32_t a_42) {
  ::BareRuby::aot::Environment_2 region_43{};
  region_43 = ::BareRuby::aot::Environment_2{};
  region_43.b_15 = 5;
  ::BareRuby::aot::three_5(environment_41->self_14, a_42, ::BareRuby::Proc{3, &region_43});
  return region_43.b_15;
}
int32_t block_11(::BareRuby::aot::Environment_2* environment_44, int32_t x_45) {
  return (environment_44->b_15 = ::BareRuby::Integer::plus(environment_44->b_15, x_45));
}
int32_t block_12(int32_t a_46, int32_t c_47) {
  int32_t b_48{};
  int32_t arg_49{};
  b_48 = 100;
  return (arg_49 = ::BareRuby::Integer::plus(a_46, b_48), ::BareRuby::Integer::plus(arg_49, c_47));
}
int32_t block_13(int32_t a_50, int32_t k_51) {
  int32_t j_52{};
  int32_t arg_53{};
  j_52 = 20;
  return (arg_53 = ::BareRuby::Integer::plus(a_50, j_52), ::BareRuby::Integer::plus(arg_53, k_51));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_54{&main_object};
    ::BareRuby::aot::Environment_1 region_55{};
    region_55 = ::BareRuby::aot::Environment_1{};
    region_55.self_14 = self_54;
    ::BareRuby::Kernel::show(::BareRuby::aot::one_3(self_54, 1, ::BareRuby::Proc{1, nullptr}));
    ::BareRuby::Kernel::show(::BareRuby::aot::two_4(self_54, 2, ::BareRuby::Proc{2, &region_55}));
    ::BareRuby::Kernel::show(::BareRuby::aot::pair_6(self_54, 1, ::BareRuby::Proc{4, nullptr}));
    ::BareRuby::Kernel::show(::BareRuby::aot::keys_7(self_54, 3, ::BareRuby::Proc{5, nullptr}));
  }
}
