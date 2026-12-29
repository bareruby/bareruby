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
  int32_t arg_31{};
  return (arg_30 = n_28, arg_31 = ::BareRuby::Integer::plus(n_28, 1), ::BareRuby::aot::block_12(arg_30, arg_31));
}
int32_t keys_7(::BareRuby::aot::Object* self_32, int32_t n_33, ::BareRuby::Proc block_34) {
  int32_t arg_35{};
  int32_t arg_36{};
  return (arg_35 = n_33, arg_36 = ::BareRuby::Integer::plus(n_33, 1), ::BareRuby::aot::block_13(arg_35, arg_36));
}
int32_t block_8(int32_t a_37) {
  int32_t b_38{};
  ::BareRuby::Nilable<int32_t> c_39{};
  int32_t arg_40{};
  int32_t arg_41{};
  b_38 = ::BareRuby::Integer::plus(a_37, 10);
  if (c_39.present) {
    return 100;
  } else {
    return (arg_40 = a_37, arg_41 = b_38, ::BareRuby::Integer::plus(arg_40, arg_41));
  }
}
int32_t block_9(int32_t a_42, int32_t b_43, ::BareRuby::Nilable<int32_t> c_44) {
  int32_t arg_45{};
  int32_t arg_46{};
  if (c_44.present) {
    return 100;
  } else {
    return (arg_45 = a_42, arg_46 = b_43, ::BareRuby::Integer::plus(arg_45, arg_46));
  }
}
int32_t block_10(::BareRuby::aot::Environment_1* environment_47, int32_t a_48) {
  ::BareRuby::aot::Environment_2 region_49{};
  region_49 = ::BareRuby::aot::Environment_2{};
  region_49.b_15 = 5;
  ::BareRuby::aot::three_5(environment_47->self_14, a_48, ::BareRuby::Proc{3, &region_49});
  return region_49.b_15;
}
int32_t block_11(::BareRuby::aot::Environment_2* environment_50, int32_t x_51) {
  int32_t arg_52{};
  int32_t arg_53{};
  return (environment_50->b_15 = (arg_52 = environment_50->b_15, arg_53 = x_51, ::BareRuby::Integer::plus(arg_52, arg_53)));
}
int32_t block_12(int32_t a_54, int32_t c_55) {
  int32_t b_56{};
  int32_t arg_57{};
  int32_t arg_58{};
  int32_t arg_59{};
  int32_t arg_60{};
  b_56 = 100;
  return (arg_59 = (arg_57 = a_54, arg_58 = b_56, ::BareRuby::Integer::plus(arg_57, arg_58)), arg_60 = c_55, ::BareRuby::Integer::plus(arg_59, arg_60));
}
int32_t block_13(int32_t a_61, int32_t k_62) {
  int32_t j_63{};
  int32_t arg_64{};
  int32_t arg_65{};
  int32_t arg_66{};
  int32_t arg_67{};
  j_63 = 20;
  return (arg_66 = (arg_64 = a_61, arg_65 = j_63, ::BareRuby::Integer::plus(arg_64, arg_65)), arg_67 = k_62, ::BareRuby::Integer::plus(arg_66, arg_67));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_68{&main_object};
    ::BareRuby::aot::Environment_1 region_69{};
    region_69 = ::BareRuby::aot::Environment_1{};
    region_69.self_14 = self_68;
    ::BareRuby::Kernel::show(::BareRuby::aot::one_3(self_68, 1, ::BareRuby::Proc{1, nullptr}));
    ::BareRuby::Kernel::show(::BareRuby::aot::two_4(self_68, 2, ::BareRuby::Proc{2, &region_69}));
    ::BareRuby::Kernel::show(::BareRuby::aot::pair_6(self_68, 1, ::BareRuby::Proc{4, nullptr}));
    ::BareRuby::Kernel::show(::BareRuby::aot::keys_7(self_68, 3, ::BareRuby::Proc{5, nullptr}));
  }
}
