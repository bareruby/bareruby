#include <cstdint>
#include "nilable.hpp"
#include "proc.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct B_1;
struct C_2;
struct Environment_3;
struct Object {};
struct B_1 {};
struct C_2 {};
struct Environment_3 {
  ::BareRuby::aot::C_2* self_18{};
  int32_t n_19{};
  ::BareRuby::Proc b_20{};
  ::BareRuby::Proc block_21{};
};
void initialize_4(::BareRuby::aot::B_1*);
void initialize_5(::BareRuby::aot::C_2*);
::BareRuby::aot::B_1* new_6(::BareRuby::aot::B_1*);
::BareRuby::aot::C_2* new_7(::BareRuby::aot::C_2*);
int32_t m_8(::BareRuby::aot::C_2*, int32_t);
int32_t m_9(::BareRuby::aot::B_1*, int32_t, ::BareRuby::Proc);
int32_t m_10(::BareRuby::aot::C_2*, int32_t, ::BareRuby::Proc);
int32_t m_11(::BareRuby::aot::B_1*, int32_t, ::BareRuby::Proc);
int32_t m_12(::BareRuby::aot::C_2*, int32_t, ::BareRuby::Proc);
void again_13(::BareRuby::aot::C_2*, int32_t, ::BareRuby::Proc);
int32_t block_14(int32_t);
int32_t block_15(int32_t);
int32_t block_16(int32_t);
void block_17(::BareRuby::aot::Environment_3*, int32_t);
void initialize_4(::BareRuby::aot::B_1* self_22) {
}
void initialize_5(::BareRuby::aot::C_2* self_23) {
}
::BareRuby::aot::B_1* new_6(::BareRuby::aot::B_1* region_24) {
  *region_24 = ::BareRuby::aot::B_1{};
  ::BareRuby::aot::initialize_4(region_24);
  return region_24;
}
::BareRuby::aot::C_2* new_7(::BareRuby::aot::C_2* region_25) {
  *region_25 = ::BareRuby::aot::C_2{};
  ::BareRuby::aot::initialize_5(region_25);
  return region_25;
}
int32_t m_8(::BareRuby::aot::C_2* self_26, int32_t n_27) {
  return -1;
}
int32_t m_9(::BareRuby::aot::B_1* self_28, int32_t n_29, ::BareRuby::Proc block_30) {
  return (block_30.literal == 1 ? ::BareRuby::aot::block_14(n_29) : ::BareRuby::aot::block_15(n_29));
}
int32_t m_10(::BareRuby::aot::C_2* self_31, int32_t n_32, ::BareRuby::Proc block_33) {
  return ::BareRuby::aot::block_16(n_32);
}
int32_t m_11(::BareRuby::aot::B_1* self_34, int32_t n_35, ::BareRuby::Proc block_36) {
  ::BareRuby::Kernel::show(::BareRuby::aot::m_9(self_34, n_35, block_36));
  return ::BareRuby::aot::m_9(self_34, ::BareRuby::Integer::plus(n_35, 1), ::BareRuby::Proc{1, nullptr});
}
int32_t m_12(::BareRuby::aot::C_2* self_37, int32_t n_38, ::BareRuby::Proc b_39) {
  ::BareRuby::aot::Environment_3 region_40{};
  region_40 = ::BareRuby::aot::Environment_3{};
  region_40.self_18 = self_37;
  region_40.n_19 = n_38;
  region_40.b_20 = b_39;
  region_40.block_21 = b_39;
  region_40.b_20 = ::BareRuby::Proc{};
  ::BareRuby::aot::again_13(self_37, 5, ::BareRuby::Proc{2, &region_40});
  return ::BareRuby::aot::m_8(self_37, region_40.n_19);
}
void again_13(::BareRuby::aot::C_2* self_41, int32_t n_42, ::BareRuby::Proc block_43) {
  ::BareRuby::aot::block_17(static_cast<::BareRuby::aot::Environment_3*>(block_43.environment), n_42);
}
int32_t block_14(int32_t x_44) {
  return ::BareRuby::Integer::plus(x_44, 100);
}
int32_t block_15(int32_t x_45) {
  return ::BareRuby::Integer::plus(x_45, 10);
}
int32_t block_16(int32_t x_46) {
  return ::BareRuby::Integer::plus(x_46, 20);
}
void block_17(::BareRuby::aot::Environment_3* environment_47, int32_t x_48) {
  int32_t arg_49{};
  int32_t arg_50{};
  ::BareRuby::Kernel::show(::BareRuby::aot::m_10(environment_47->self_18, (arg_49 = environment_47->n_19, arg_50 = x_48, ::BareRuby::Integer::plus(arg_49, arg_50)), environment_47->block_21));
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_51{&main_object};
    ::BareRuby::aot::B_1 region_52{};
    ::BareRuby::aot::C_2 region_53{};
    ::BareRuby::Kernel::show(::BareRuby::aot::m_11(::BareRuby::aot::new_6(&region_52), 1, ::BareRuby::Proc{3, nullptr}));
    ::BareRuby::Kernel::show(::BareRuby::aot::m_12(::BareRuby::aot::new_7(&region_53), 3, ::BareRuby::Proc{4, nullptr}));
  }
}
