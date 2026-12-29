#include <cstdint>
#include <exception>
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
  ::BareRuby::Nilable<int32_t> n{};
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
::BareRuby::Nilable<int32_t> n_7(::BareRuby::aot::P_1*);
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
  return (self_23->n = ::BareRuby::Nilable<int32_t>{true, n_24}).value;
}
::BareRuby::Nilable<int32_t> n_7(::BareRuby::aot::P_1* self_25) {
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
  int32_t arg_43{};
  int32_t arg_44{};
  int32_t arg_45{};
  return (arg_43 = x_42, arg_44 = x_42, arg_45 = x_42, region_41->assign({arg_43, arg_44, arg_45}));
}
void block_13(::BareRuby::aot::Environment_2* environment_46, int32_t x_47) {
  ::BareRuby::aot::Environment_3 region_48{};
  region_48 = ::BareRuby::aot::Environment_3{};
  region_48.x_19 = x_47;
  region_48.outer = environment_46;
  ::BareRuby::aot::again_10(environment_46->self_15, 4, ::BareRuby::Proc{3, &region_48});
}
void block_14(::BareRuby::aot::Environment_3* environment_49, int32_t y_50) {
  int32_t arg_51{};
  int32_t arg_52{};
  int32_t arg_53{};
  std::size_t choice_54{};
  arg_53 = (arg_51 = environment_49->x_19, arg_52 = y_50, ::BareRuby::Integer::plus(arg_51, arg_52));
  choice_54 = ::BareRuby::moving::unused({{environment_49->outer->region_17}, {environment_49->outer->region_18}}, {environment_49->outer->q_16});
  environment_49->outer->q_16 = ::BareRuby::aot::new_4(::BareRuby::moving::chosen({environment_49->outer->region_17, environment_49->outer->region_18}, choice_54), arg_53);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_55{&main_object};
    ::BareRuby::Array<int32_t>* a_56{};
    ::BareRuby::aot::P_1 region_62{};
    ::BareRuby::aot::P_1 region_63{};
    ::BareRuby::Nilable<int32_t> arg_64{};
    ::BareRuby::Nilable<int32_t> arg_65{};
    ::BareRuby::aot::Environment_2 region_57{};
    ::BareRuby::aot::P_1 region_58{};
    ::BareRuby::aot::P_1 region_59{};
    ::BareRuby::ArrayRegion<int32_t, 1> region_60{};
    ::BareRuby::ArrayRegion<int32_t, 3> region_61{};
    region_57 = ::BareRuby::aot::Environment_2{};
    region_57.self_15 = self_55;
    region_57.region_17 = &region_58;
    region_57.region_18 = &region_59;
    (arg_64 = ::BareRuby::aot::n_7(::BareRuby::aot::make_8(self_55, &region_62, &region_63, 5, ::BareRuby::Proc{1, nullptr})), (arg_64.present ? static_cast<void>(::BareRuby::Kernel::show(arg_64.value)) : std::terminate()));
    region_57.q_16 = nullptr;
    ::BareRuby::aot::again_10(self_55, 3, ::BareRuby::Proc{2, &region_57});
    (arg_65 = (region_57.q_16 != nullptr ? ::BareRuby::aot::n_7(region_57.q_16) : ::BareRuby::Nilable<int32_t>{true, 0}), (arg_65.present ? static_cast<void>(::BareRuby::Kernel::show(arg_65.value)) : std::terminate()));
    a_56 = ::BareRuby::aot::list_9(self_55, &region_60, &region_61, 8, ::BareRuby::Proc{4, nullptr});
    ::BareRuby::Kernel::show(::BareRuby::aot::length_5(a_56));
  }
}
