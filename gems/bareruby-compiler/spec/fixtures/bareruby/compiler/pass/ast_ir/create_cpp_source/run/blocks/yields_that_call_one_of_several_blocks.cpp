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
  int32_t arg_17{};
  return (arg_16 = n_14, arg_17 = ::BareRuby::aot::count_2(self_13, n_14), (block_15.literal == 1 ? ::BareRuby::aot::block_5(static_cast<::BareRuby::aot::Environment_1*>(block_15.environment), arg_16, arg_17) : block_15.literal == 2 ? ::BareRuby::aot::block_6(arg_16, arg_17) : ::BareRuby::aot::block_7(arg_16, ::BareRuby::Nilable<int32_t>{true, arg_17})));
}
void once_4(::BareRuby::aot::Object* self_18, int32_t n_19, ::BareRuby::Proc block_20) {
  (block_20.literal == 4 ? ::BareRuby::aot::block_8(static_cast<::BareRuby::aot::Environment_1*>(block_20.environment), n_19) : ::BareRuby::aot::block_9(n_19));
}
int32_t block_5(::BareRuby::aot::Environment_1* environment_21, int32_t a_22, int32_t b_23) {
  int32_t arg_24{};
  int32_t arg_25{};
  return (arg_24 = b_23, arg_25 = environment_21->t_10, ::BareRuby::Integer::plus(arg_24, arg_25));
}
int32_t block_6(int32_t a_26, int32_t b_27) {
  return 7;
}
int32_t block_7(int32_t a_28, ::BareRuby::Nilable<int32_t> b_29) {
  if (::BareRuby::Integer::less(a_28, 9)) {
    b_29 = ::BareRuby::Nilable<int32_t>{};
  }
  if (b_29.present) {
    return 1;
  } else {
    return a_28;
  }
}
void block_8(::BareRuby::aot::Environment_1* environment_30, int32_t a_31) {
  environment_30->t_10 = a_31;
}
void block_9(int32_t a_32) {
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_33{&main_object};
    ::BareRuby::aot::Environment_1 region_34{};
    region_34 = ::BareRuby::aot::Environment_1{};
    region_34.t_10 = 1;
    ::BareRuby::Kernel::show(::BareRuby::aot::pick_3(self_33, 1, ::BareRuby::Proc{1, &region_34}));
    ::BareRuby::Kernel::show(::BareRuby::aot::pick_3(self_33, 2, ::BareRuby::Proc{2, nullptr}));
    ::BareRuby::Kernel::show(::BareRuby::aot::pick_3(self_33, 3, ::BareRuby::Proc{3, nullptr}));
    ::BareRuby::aot::once_4(self_33, 4, ::BareRuby::Proc{4, &region_34});
    ::BareRuby::aot::once_4(self_33, 5, ::BareRuby::Proc{5, nullptr});
    ::BareRuby::Kernel::show(region_34.t_10);
  }
}
