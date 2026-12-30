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
  environment_22->t_11 = ::BareRuby::Integer::plus(environment_22->t_11, x_23);
  return environment_22->t_11;
}
int32_t block_10(int32_t x_24) {
  return 0;
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_25{&main_object};
    int32_t i_26{};
    ::BareRuby::aot::A_1* a_27{};
    ::BareRuby::Proc k_28{};
    int32_t arg_31{};
    ::BareRuby::Nilable<int32_t> left_32{};
    ::BareRuby::aot::Environment_2 region_29{};
    ::BareRuby::aot::A_1 region_30{};
    region_29 = ::BareRuby::aot::Environment_2{};
    region_29.t_11 = 1;
    i_26 = 0;
    while (::BareRuby::Integer::less(i_26, 2)) {
      a_27 = ::BareRuby::aot::new_4(&region_30);
      if (::BareRuby::Integer::less(0, i_26)) {
        a_27 = nullptr;
      }
      k_28 = ::BareRuby::aot::keep_7(self_25, ::BareRuby::Proc{1, nullptr});
      if (::BareRuby::Integer::less(i_26, 1)) {
        k_28 = ::BareRuby::Proc{};
      }
      ::BareRuby::Kernel::show((arg_31 = ::BareRuby::Integer::plus(i_26, 1), (a_27 != nullptr ? ::BareRuby::aot::m_5(a_27, arg_31, ::BareRuby::Proc{2, &region_29}) : ::BareRuby::aot::m_6(arg_31, ::BareRuby::Proc{2, &region_29}))));
      ::BareRuby::Kernel::show((a_27 != nullptr ? ::BareRuby::aot::m_5(a_27, 3, k_28) : ::BareRuby::aot::m_6(3, k_28)));
      i_26 = ::BareRuby::Integer::plus(i_26, 1);
    }
    ::BareRuby::Kernel::show(((left_32 = (a_27 != nullptr ? ::BareRuby::Nilable<int32_t>{true, ::BareRuby::aot::m_5(a_27, 4, ::BareRuby::Proc{3, nullptr})} : ::BareRuby::Nilable<int32_t>{})).present ? left_32.value : 9));
  }
}
