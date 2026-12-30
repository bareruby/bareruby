#include <cstdint>
#include "nilable.hpp"
#include "proc.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Environment_1;
struct Object {};
struct Environment_1 {
  int32_t t_10{};
};
int32_t count_2(::BareRuby::aot::Object*, int32_t);
int32_t pick_3(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
void once_4(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t block_5(::BareRuby::aot::Environment_1*, int32_t, int32_t);
int32_t block_6(int32_t, int32_t);
int32_t block_7(int32_t, ::BareRuby::Nilable<int32_t>);
void block_8(::BareRuby::aot::Environment_1*, int32_t);
void block_9(int32_t);
int32_t count_2(::BareRuby::aot::Object* self_11, int32_t n_12) {
  ::BareRuby::Kernel::show(n_12);
  return ::BareRuby::Integer::plus(n_12, 1);
}
int32_t pick_3(::BareRuby::aot::Object* self_13, int32_t n_14, ::BareRuby::Proc block_15) {
  int32_t arg_16{};
  return (arg_16 = ::BareRuby::aot::count_2(self_13, n_14), (block_15.literal == 1 ? ::BareRuby::aot::block_5(static_cast<::BareRuby::aot::Environment_1*>(block_15.environment), n_14, arg_16) : block_15.literal == 2 ? ::BareRuby::aot::block_6(n_14, arg_16) : ::BareRuby::aot::block_7(n_14, ::BareRuby::Nilable<int32_t>{true, arg_16})));
}
void once_4(::BareRuby::aot::Object* self_17, int32_t n_18, ::BareRuby::Proc block_19) {
  (block_19.literal == 4 ? ::BareRuby::aot::block_8(static_cast<::BareRuby::aot::Environment_1*>(block_19.environment), n_18) : ::BareRuby::aot::block_9(n_18));
}
int32_t block_5(::BareRuby::aot::Environment_1* environment_20, int32_t a_21, int32_t b_22) {
  return ::BareRuby::Integer::plus(b_22, environment_20->t_10);
}
int32_t block_6(int32_t a_23, int32_t b_24) {
  return 7;
}
int32_t block_7(int32_t a_25, ::BareRuby::Nilable<int32_t> b_26) {
  if (::BareRuby::Integer::less(a_25, 9)) {
    b_26 = ::BareRuby::Nilable<int32_t>{};
  }
  if (b_26.present) {
    return 1;
  } else {
    return a_25;
  }
}
void block_8(::BareRuby::aot::Environment_1* environment_27, int32_t a_28) {
  environment_27->t_10 = a_28;
}
void block_9(int32_t a_29) {
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_30{&main_object};
    ::BareRuby::aot::Environment_1 region_31{};
    region_31 = ::BareRuby::aot::Environment_1{};
    region_31.t_10 = 1;
    ::BareRuby::Kernel::show(::BareRuby::aot::pick_3(self_30, 1, ::BareRuby::Proc{1, &region_31}));
    ::BareRuby::Kernel::show(::BareRuby::aot::pick_3(self_30, 2, ::BareRuby::Proc{2, nullptr}));
    ::BareRuby::Kernel::show(::BareRuby::aot::pick_3(self_30, 3, ::BareRuby::Proc{3, nullptr}));
    ::BareRuby::aot::once_4(self_30, 4, ::BareRuby::Proc{4, &region_31});
    ::BareRuby::aot::once_4(self_30, 5, ::BareRuby::Proc{5, nullptr});
    ::BareRuby::Kernel::show(region_31.t_10);
  }
}
