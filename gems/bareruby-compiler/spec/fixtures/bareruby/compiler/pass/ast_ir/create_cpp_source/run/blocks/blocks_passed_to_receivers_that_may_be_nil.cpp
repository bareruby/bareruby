#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "proc.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct A_1;
struct Environment_2;
struct Object {};
struct A_1 {};
struct Environment_2 {
  int32_t t_11{};
};
void initialize_3(::BareRuby::aot::A_1*);
::BareRuby::aot::A_1* new_4(::BareRuby::aot::A_1*);
int32_t m_5(::BareRuby::aot::A_1*, int32_t, ::BareRuby::Proc);
int32_t m_6(int32_t, ::BareRuby::Proc);
::BareRuby::Proc keep_7(::BareRuby::aot::Object*, ::BareRuby::Proc);
int32_t block_8(int32_t);
int32_t block_9(::BareRuby::aot::Environment_2*, int32_t);
int32_t block_10(int32_t);
void initialize_3(::BareRuby::aot::A_1* self_12) {
}
::BareRuby::aot::A_1* new_4(::BareRuby::aot::A_1* region_13) {
  *region_13 = ::BareRuby::aot::A_1{};
  ::BareRuby::aot::initialize_3(region_13);
  return region_13;
}
int32_t m_5(::BareRuby::aot::A_1* self_14, int32_t n_15, ::BareRuby::Proc block_16) {
  if (block_16.literal != 0) {
    return ((block_16.literal != 0 ? static_cast<void>(0) : std::terminate()), (block_16.literal == 1 ? ::BareRuby::aot::block_8(n_15) : block_16.literal == 2 ? ::BareRuby::aot::block_9(static_cast<::BareRuby::aot::Environment_2*>(block_16.environment), n_15) : ::BareRuby::aot::block_10(n_15)));
  } else {
    return -1;
  }
}
int32_t m_6(int32_t n_17, ::BareRuby::Proc block_18) {
  if (block_18.literal != 0) {
    return ::BareRuby::Integer::plus(((block_18.literal != 0 ? static_cast<void>(0) : std::terminate()), (block_18.literal == 1 ? ::BareRuby::aot::block_8(n_17) : ::BareRuby::aot::block_9(static_cast<::BareRuby::aot::Environment_2*>(block_18.environment), n_17))), 100);
  } else {
    return -2;
  }
}
::BareRuby::Proc keep_7(::BareRuby::aot::Object* self_19, ::BareRuby::Proc b_20) {
  return b_20;
}
int32_t block_8(int32_t x_21) {
  return ::BareRuby::Integer::plus(x_21, 5);
}
int32_t block_9(::BareRuby::aot::Environment_2* environment_22, int32_t x_23) {
  int32_t arg_24{};
  int32_t arg_25{};
  environment_22->t_11 = (arg_24 = environment_22->t_11, arg_25 = x_23, ::BareRuby::Integer::plus(arg_24, arg_25));
  return environment_22->t_11;
}
int32_t block_10(int32_t x_26) {
  return 0;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_27{&main_object};
    int32_t i_28{};
    ::BareRuby::aot::A_1* a_29{};
    ::BareRuby::Proc k_30{};
    ::BareRuby::aot::A_1* arg_33{};
    int32_t arg_34{};
    ::BareRuby::aot::A_1* arg_35{};
    ::BareRuby::Proc arg_36{};
    ::BareRuby::Nilable<int32_t> left_37{};
    ::BareRuby::aot::Environment_2 region_31{};
    ::BareRuby::aot::A_1 region_32{};
    region_31 = ::BareRuby::aot::Environment_2{};
    region_31.t_11 = 1;
    i_28 = 0;
    while (::BareRuby::Integer::less(i_28, 2)) {
      a_29 = ::BareRuby::aot::new_4(&region_32);
      if (::BareRuby::Integer::less(0, i_28)) {
        a_29 = nullptr;
      }
      k_30 = ::BareRuby::aot::keep_7(self_27, ::BareRuby::Proc{1, nullptr});
      if (::BareRuby::Integer::less(i_28, 1)) {
        k_30 = ::BareRuby::Proc{};
      }
      ::BareRuby::Kernel::show((arg_33 = a_29, arg_34 = ::BareRuby::Integer::plus(i_28, 1), (arg_33 != nullptr ? ::BareRuby::aot::m_5(arg_33, arg_34, ::BareRuby::Proc{2, &region_31}) : ::BareRuby::aot::m_6(arg_34, ::BareRuby::Proc{2, &region_31}))));
      ::BareRuby::Kernel::show((arg_35 = a_29, arg_36 = k_30, (arg_35 != nullptr ? ::BareRuby::aot::m_5(arg_35, 3, arg_36) : ::BareRuby::aot::m_6(3, arg_36))));
      i_28 = ::BareRuby::Integer::plus(i_28, 1);
    }
    ::BareRuby::Kernel::show(((left_37 = (a_29 != nullptr ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::m_5(a_29, 4, ::BareRuby::Proc{3, nullptr})} : ::BareRuby::Nilable<int32_t>{})).present ? left_37.value : 9));
  }
}
