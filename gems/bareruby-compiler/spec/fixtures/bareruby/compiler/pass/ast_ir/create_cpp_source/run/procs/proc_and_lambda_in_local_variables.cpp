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
  environment_11->t_6 = ::BareRuby::Integer::plus(environment_11->t_6, x_12);
  return environment_11->t_6;
}
int32_t block_5(int32_t x_13) {
  return ::BareRuby::Integer::plus(x_13, 1);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_14{&main_object};
    ::BareRuby::Proc f_15{};
    ::BareRuby::Proc g_16{};
    int32_t arg_18{};
    ::BareRuby::aot::Environment_1 region_17{};
    region_17 = ::BareRuby::aot::Environment_1{};
    region_17.t_6 = 1;
    f_15 = ::BareRuby::Proc{1, &region_17};
    g_16 = ::BareRuby::Proc{2, nullptr};
    ::BareRuby::aot::call_2(f_15, 2);
    ::BareRuby::Kernel::show(::BareRuby::aot::call_2(f_15, 3));
    ::BareRuby::Kernel::show(region_17.t_6);
    ::BareRuby::Kernel::show((arg_18 = ::BareRuby::aot::call_2(f_15, 4), ::BareRuby::aot::call_3(g_16, arg_18)));
  }
}
