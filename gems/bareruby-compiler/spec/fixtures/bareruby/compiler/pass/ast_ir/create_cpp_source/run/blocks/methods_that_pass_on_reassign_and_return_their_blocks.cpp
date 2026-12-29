#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "proc.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t call_1(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t call_2(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t through_3(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t swap_4(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
::BareRuby::Proc keep_5(::BareRuby::aot::Object*, ::BareRuby::Proc);
int32_t block_6(int32_t);
int32_t block_7(int32_t);
int32_t block_8(int32_t);
int32_t call_1(::BareRuby::aot::Object* self_9, int32_t n_10, ::BareRuby::Proc b_11) {
  return ::BareRuby::aot::block_6(n_10);
}
int32_t call_2(::BareRuby::aot::Object* self_12, int32_t n_13, ::BareRuby::Proc b_14) {
  if (b_14.literal != 0) {
    return ((b_14.literal != 0 ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::block_7(n_13));
  } else {
    return -1;
  }
}
int32_t through_3(::BareRuby::aot::Object* self_15, int32_t n_16, ::BareRuby::Proc block_17) {
  return ::BareRuby::aot::call_1(self_15, n_16, block_17);
}
int32_t swap_4(::BareRuby::aot::Object* self_18, int32_t n_19, ::BareRuby::Proc b_20) {
  ::BareRuby::Proc b_21{b_20};
  int32_t m_22{};
  if (::BareRuby::Integer::less(n_19, 1)) {
    b_21 = ::BareRuby::Proc{};
  }
  m_22 = ((b_20.literal != 0 ? static_cast<void>(0) : std::terminate()), ::BareRuby::aot::block_8(n_19));
  if (b_21.literal != 0) {
    return m_22;
  } else {
    return ::BareRuby::Integer::plus(m_22, 20);
  }
}
::BareRuby::Proc keep_5(::BareRuby::aot::Object* self_23, ::BareRuby::Proc b_24) {
  return b_24;
}
int32_t block_6(int32_t x_25) {
  return ::BareRuby::Integer::plus(x_25, 5);
}
int32_t block_7(int32_t x_26) {
  return ::BareRuby::Integer::plus(x_26, 7);
}
int32_t block_8(int32_t x_27) {
  return ::BareRuby::Integer::plus(x_27, 6);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_28{&main_object};
    ::BareRuby::Proc k_29{};
    int32_t arg_30{};
    ::BareRuby::Proc arg_31{};
    ::BareRuby::Kernel::show(::BareRuby::aot::through_3(self_28, 1, ::BareRuby::Proc{1, nullptr}));
    ::BareRuby::Kernel::show(::BareRuby::aot::swap_4(self_28, 0, ::BareRuby::Proc{2, nullptr}));
    k_29 = ::BareRuby::aot::keep_5(self_28, ::BareRuby::Proc{3, nullptr});
    ::BareRuby::Kernel::show((arg_30 = ::BareRuby::Integer::plus(1, 2), arg_31 = k_29, ::BareRuby::aot::call_2(self_28, arg_30, arg_31)));
    if (::BareRuby::Integer::less(0, 1)) {
      k_29 = ::BareRuby::Proc{};
    }
    ::BareRuby::Kernel::show(::BareRuby::aot::call_2(self_28, 1, k_29));
  }
}
