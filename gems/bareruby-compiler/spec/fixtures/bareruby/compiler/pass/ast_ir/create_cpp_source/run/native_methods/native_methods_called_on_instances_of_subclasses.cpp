#include <cstdint>
#include "nilable.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Red_1;
struct Object {};
struct Red_1 : ::BareRuby::aot::Led {
  ::BareRuby::aot::Led* pair{};
};
::BareRuby::aot::Red_1* new_2(::BareRuby::aot::Red_1*, int32_t);
::BareRuby::aot::Led* new_3(::BareRuby::aot::Led*, int32_t);
::BareRuby::aot::Board::Pin* new_4(::BareRuby::aot::Board::Pin*, int32_t);
int32_t name_set_5(::BareRuby::aot::Red_1*, int32_t);
int32_t initialize_6(::BareRuby::aot::Red_1*, int32_t);
int32_t initialize_7(::BareRuby::aot::Led*, int32_t);
int32_t initialize_8(::BareRuby::aot::Board::Pin*, int32_t);
int32_t level_set_9(::BareRuby::aot::Red_1*, int32_t);
::BareRuby::aot::Led* pair_set_10(::BareRuby::aot::Red_1*, ::BareRuby::aot::Led*);
::BareRuby::aot::Red_1* new_2(::BareRuby::aot::Red_1* region_11, int32_t forwarded_12) {
  *region_11 = ::BareRuby::aot::Red_1{};
  ::BareRuby::aot::initialize_6(region_11, forwarded_12);
  return region_11;
}
::BareRuby::aot::Led* new_3(::BareRuby::aot::Led* region_13, int32_t forwarded_14) {
  *region_13 = ::BareRuby::aot::Led{};
  ::BareRuby::aot::initialize_7(region_13, forwarded_14);
  return region_13;
}
::BareRuby::aot::Board::Pin* new_4(::BareRuby::aot::Board::Pin* region_15, int32_t forwarded_16) {
  *region_15 = ::BareRuby::aot::Board::Pin{};
  ::BareRuby::aot::initialize_8(region_15, forwarded_16);
  return region_15;
}
int32_t name_set_5(::BareRuby::aot::Red_1* self_17, int32_t number_18) {
  return (self_17->name = ::BareRuby::Nilable<int32_t>{true, number_18}).value;
}
int32_t initialize_6(::BareRuby::aot::Red_1* self_19, int32_t number_20) {
  return (self_19->number = ::BareRuby::Nilable<int32_t>{true, number_20}).value;
}
int32_t initialize_7(::BareRuby::aot::Led* self_21, int32_t number_22) {
  return (self_21->number = ::BareRuby::Nilable<int32_t>{true, number_22}).value;
}
int32_t initialize_8(::BareRuby::aot::Board::Pin* self_23, int32_t number_24) {
  return (self_23->number = ::BareRuby::Nilable<int32_t>{true, number_24}).value;
}
int32_t level_set_9(::BareRuby::aot::Red_1* self_25, int32_t level_26) {
  return (self_25->level = ::BareRuby::Nilable<int32_t>{true, level_26}).value;
}
::BareRuby::aot::Led* pair_set_10(::BareRuby::aot::Red_1* self_27, ::BareRuby::aot::Led* pair_28) {
  self_27->number = ::BareRuby::Nilable<int32_t>{true, 5};
  return (self_27->pair = pair_28);
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_29{&main_object};
    ::BareRuby::aot::Red_1* red_30{};
    ::BareRuby::aot::Red_1* arg_33{};
    ::BareRuby::aot::Led* arg_34{};
    ::BareRuby::aot::Board::Pin* arg_35{};
    ::BareRuby::aot::Board::Pin region_36{};
    ::BareRuby::aot::Board::Pin* arg_37{};
    ::BareRuby::aot::Red_1 region_31{};
    ::BareRuby::aot::Led region_32{};
    red_30 = ::BareRuby::aot::new_2(&region_31, 3);
    ::BareRuby::aot::name_set_5(red_30, 40);
    ::BareRuby::aot::level_set_9(red_30, 600);
    (arg_33 = red_30, arg_34 = ::BareRuby::aot::new_3(&region_32, 7), ::BareRuby::aot::pair_set_10(arg_33, arg_34));
    ::BareRuby::Object::show((arg_35 = red_30, arg_37 = ::BareRuby::aot::new_4(&region_36, 1000), ::BareRuby::Board::Pin::sum(arg_35, arg_37)));
    ::BareRuby::Object::show(::BareRuby::Led::level(red_30));
  }
}
