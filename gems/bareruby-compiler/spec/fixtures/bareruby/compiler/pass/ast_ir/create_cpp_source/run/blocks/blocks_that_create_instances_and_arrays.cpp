#include <cstdint>
#include "nilable.hpp"
#include "array.hpp"
#include "proc.hpp"
#include "moving.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct P_1;
struct Environment_2;
struct Environment_3;
struct Object {};
struct P_1 {
  int32_t n{};
};
struct Environment_2 {
  ::BareRuby::aot::Object* self_15{};
  ::BareRuby::aot::P_1* q_16{};
  ::BareRuby::aot::P_1* region_17{};
  ::BareRuby::aot::P_1* region_18{};
};
struct Environment_3 {
  int32_t x_19{};
  ::BareRuby::aot::Environment_2* outer{};
};
::BareRuby::aot::P_1* new_4(::BareRuby::aot::P_1*, int32_t);
int32_t length_5(::BareRuby::Array<int32_t>*);
int32_t initialize_6(::BareRuby::aot::P_1*, int32_t);
int32_t n_7(::BareRuby::aot::P_1*);
::BareRuby::aot::P_1* make_8(::BareRuby::aot::Object*, ::BareRuby::aot::P_1*, ::BareRuby::aot::P_1*, int32_t, ::BareRuby::Proc);
::BareRuby::Array<int32_t>* list_9(::BareRuby::aot::Object*, ::BareRuby::ArrayRegion<int32_t, 1>*, ::BareRuby::ArrayRegion<int32_t, 3>*, int32_t, ::BareRuby::Proc);
void again_10(::BareRuby::aot::Object*, int32_t, ::BareRuby::Proc);
::BareRuby::aot::P_1* block_11(::BareRuby::aot::P_1*, int32_t);
::BareRuby::Array<int32_t>* block_12(::BareRuby::ArrayRegion<int32_t, 3>*, int32_t);
void block_13(::BareRuby::aot::Environment_2*, int32_t);
void block_14(::BareRuby::aot::Environment_3*, int32_t);
::BareRuby::aot::P_1* new_4(::BareRuby::aot::P_1* region_20, int32_t forwarded_21) {
  *region_20 = ::BareRuby::aot::P_1{};
  ::BareRuby::aot::initialize_6(region_20, forwarded_21);
  return region_20;
}
int32_t length_5(::BareRuby::Array<int32_t>* self_22) {
  return self_22->length;
}
int32_t initialize_6(::BareRuby::aot::P_1* self_23, int32_t n_24) {
  return (self_23->n = n_24);
}
int32_t n_7(::BareRuby::aot::P_1* self_25) {
  return self_25->n;
}
::BareRuby::aot::P_1* make_8(::BareRuby::aot::Object* self_26, ::BareRuby::aot::P_1* region_27, ::BareRuby::aot::P_1* region_28, int32_t n_29, ::BareRuby::Proc block_30) {
  return ::BareRuby::aot::block_11(region_28, n_29);
}
::BareRuby::Array<int32_t>* list_9(::BareRuby::aot::Object* self_31, ::BareRuby::ArrayRegion<int32_t, 1>* region_32, ::BareRuby::ArrayRegion<int32_t, 3>* region_33, int32_t n_34, ::BareRuby::Proc block_35) {
  return ::BareRuby::aot::block_12(region_33, n_34);
}
void again_10(::BareRuby::aot::Object* self_36, int32_t n_37, ::BareRuby::Proc block_38) {
  (block_38.literal == 2 ? ::BareRuby::aot::block_13(static_cast<::BareRuby::aot::Environment_2*>(block_38.environment), n_37) : ::BareRuby::aot::block_14(static_cast<::BareRuby::aot::Environment_3*>(block_38.environment), n_37));
}
::BareRuby::aot::P_1* block_11(::BareRuby::aot::P_1* region_39, int32_t x_40) {
  return ::BareRuby::aot::new_4(region_39, ::BareRuby::Integer::plus(x_40, 1));
}
::BareRuby::Array<int32_t>* block_12(::BareRuby::ArrayRegion<int32_t, 3>* region_41, int32_t x_42) {
  return region_41->assign({x_42, x_42, x_42});
}
void block_13(::BareRuby::aot::Environment_2* environment_43, int32_t x_44) {
  ::BareRuby::aot::Environment_3 region_45{};
  region_45 = ::BareRuby::aot::Environment_3{};
  region_45.x_19 = x_44;
  region_45.outer = environment_43;
  ::BareRuby::aot::again_10(environment_43->self_15, 4, ::BareRuby::Proc{3, &region_45});
}
void block_14(::BareRuby::aot::Environment_3* environment_46, int32_t y_47) {
  int32_t arg_48{};
  std::size_t choice_49{};
  arg_48 = ::BareRuby::Integer::plus(environment_46->x_19, y_47);
  choice_49 = ::BareRuby::moving::unused({{environment_46->outer->region_17}, {environment_46->outer->region_18}}, {environment_46->outer->q_16});
  environment_46->outer->q_16 = ::BareRuby::aot::new_4(::BareRuby::moving::chosen({environment_46->outer->region_17, environment_46->outer->region_18}, choice_49), arg_48);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_50{&main_object};
    ::BareRuby::Array<int32_t>* a_51{};
    ::BareRuby::aot::P_1 region_57{};
    ::BareRuby::aot::P_1 region_58{};
    ::BareRuby::aot::Environment_2 region_52{};
    ::BareRuby::aot::P_1 region_53{};
    ::BareRuby::aot::P_1 region_54{};
    ::BareRuby::ArrayRegion<int32_t, 1> region_55{};
    ::BareRuby::ArrayRegion<int32_t, 3> region_56{};
    region_52 = ::BareRuby::aot::Environment_2{};
    region_52.self_15 = self_50;
    region_52.region_17 = &region_53;
    region_52.region_18 = &region_54;
    ::BareRuby::Kernel::show(::BareRuby::aot::n_7(::BareRuby::aot::make_8(self_50, &region_57, &region_58, 5, ::BareRuby::Proc{1, nullptr})));
    region_52.q_16 = nullptr;
    ::BareRuby::aot::again_10(self_50, 3, ::BareRuby::Proc{2, &region_52});
    ::BareRuby::Kernel::show((region_52.q_16 != nullptr ? ::BareRuby::aot::n_7(region_52.q_16) : 0));
    a_51 = ::BareRuby::aot::list_9(self_50, &region_55, &region_56, 8, ::BareRuby::Proc{4, nullptr});
    ::BareRuby::Kernel::show(::BareRuby::aot::length_5(a_51));
  }
}
