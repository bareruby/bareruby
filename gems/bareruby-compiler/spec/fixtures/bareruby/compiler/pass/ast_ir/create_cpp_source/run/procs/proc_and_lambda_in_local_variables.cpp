#include <cstdint>
#include "nilable.hpp"
#include "proc.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Environment_1;
struct Object {};
struct Environment_1 {
  int32_t t_6{};
};
int32_t call_2(::BareRuby::Proc, int32_t);
int32_t call_3(::BareRuby::Proc, int32_t);
int32_t block_4(::BareRuby::aot::Environment_1*, int32_t);
int32_t block_5(int32_t);
int32_t call_2(::BareRuby::Proc self_7, int32_t forwarded_8) {
  return ::BareRuby::aot::block_4(static_cast<::BareRuby::aot::Environment_1*>(self_7.environment), forwarded_8);
}
int32_t call_3(::BareRuby::Proc self_9, int32_t forwarded_10) {
  return ::BareRuby::aot::block_5(forwarded_10);
}
int32_t block_4(::BareRuby::aot::Environment_1* environment_11, int32_t x_12) {
  int32_t arg_13{};
  int32_t arg_14{};
  environment_11->t_6 = (arg_13 = environment_11->t_6, arg_14 = x_12, ::BareRuby::Integer::plus(arg_13, arg_14));
  return environment_11->t_6;
}
int32_t block_5(int32_t x_15) {
  return ::BareRuby::Integer::plus(x_15, 1);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_16{&main_object};
    ::BareRuby::Proc f_17{};
    ::BareRuby::Proc g_18{};
    ::BareRuby::Proc arg_20{};
    int32_t arg_21{};
    ::BareRuby::aot::Environment_1 region_19{};
    region_19 = ::BareRuby::aot::Environment_1{};
    region_19.t_6 = 1;
    f_17 = ::BareRuby::Proc{1, &region_19};
    g_18 = ::BareRuby::Proc{2, nullptr};
    ::BareRuby::aot::call_2(f_17, 2);
    ::BareRuby::Kernel::show(::BareRuby::aot::call_2(f_17, 3));
    ::BareRuby::Kernel::show(region_19.t_6);
    ::BareRuby::Kernel::show((arg_20 = g_18, arg_21 = ::BareRuby::aot::call_2(f_17, 4), ::BareRuby::aot::call_3(arg_20, arg_21)));
  }
}
