#include <cstdint>
#include "nilable.hpp"
#include "proc.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Object {};
int32_t count_1(::BareRuby::aot::Object*, int32_t);
int32_t twice_2(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
void pass_3(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
int32_t block_4(int32_t);
void block_5(int32_t);
int32_t count_1(::BareRuby::aot::Object* self_6, int32_t v_7) {
  ::BareRuby::Kernel::show(v_7);
  return v_7;
}
int32_t twice_2(::BareRuby::aot::Object* self_8, int32_t n_9, ::BareRuby::Proc block_10) {
  int32_t a_11{};
  int32_t arg_12{};
  int32_t arg_13{};
  a_11 = (arg_12 = ::BareRuby::aot::count_1(self_8, n_9), arg_13 = ::BareRuby::aot::count_1(self_8, 8), ::BareRuby::aot::block_4(arg_12));
  return ::BareRuby::Integer::plus(::BareRuby::aot::block_4(a_11), 1);
}
void pass_3(::BareRuby::aot::Object* self_14, int32_t n_15, ::BareRuby::Proc block_16) {
  ::BareRuby::aot::block_5(n_15);
}
int32_t block_4(int32_t x_17) {
  return ::BareRuby::Integer::plus(x_17, 1);
}
void block_5(int32_t x_18) {
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_19{&main_object};
    ::BareRuby::Kernel::show(::BareRuby::aot::twice_2(self_19, 3, ::BareRuby::Proc{1, nullptr}));
    ::BareRuby::aot::pass_3(self_19, 1, ::BareRuby::Proc{2, nullptr});
  }
}
