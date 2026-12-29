#include <cstdint>
#include <exception>
#include "nilable.hpp"
#include "main.native.hpp"

namespace BareRuby::aot {
struct Bus_1;
struct Object {};
struct Bus_1 {
  ::BareRuby::Nilable<int32_t> id{};
};
::BareRuby::aot::Bus_1* new_2(::BareRuby::aot::Bus_1*, int32_t);
::BareRuby::aot::Board::Pin* new_3(::BareRuby::aot::Board::Pin*, int32_t, ::BareRuby::aot::Bus_1*);
int32_t initialize_4(::BareRuby::aot::Bus_1*, int32_t);
void initialize_5(::BareRuby::aot::Board::Pin*, int32_t, ::BareRuby::aot::Bus_1*);
::BareRuby::Nilable<int32_t> level_6(::BareRuby::aot::Board::Pin*);
::BareRuby::aot::Board::Pin* maybe_7(::BareRuby::aot::Object*, ::BareRuby::aot::Board::Pin*, bool);
::BareRuby::aot::Bus_1* new_2(::BareRuby::aot::Bus_1* region_8, int32_t forwarded_9) {
  *region_8 = ::BareRuby::aot::Bus_1{};
  ::BareRuby::aot::initialize_4(region_8, forwarded_9);
  return region_8;
}
::BareRuby::aot::Board::Pin* new_3(::BareRuby::aot::Board::Pin* region_10, int32_t forwarded_11, ::BareRuby::aot::Bus_1* forwarded_12) {
  int32_t arg_13{};
  ::BareRuby::aot::Bus_1* arg_14{};
  arg_13 = forwarded_11;
  arg_14 = forwarded_12;
  *region_10 = ::BareRuby::aot::Board::Pin{};
  ::BareRuby::aot::initialize_5(region_10, arg_13, arg_14);
  return region_10;
}
int32_t initialize_4(::BareRuby::aot::Bus_1* self_15, int32_t id_16) {
  return (self_15->id = ::BareRuby::Nilable<int32_t>{true, id_16}).value;
}
void initialize_5(::BareRuby::aot::Board::Pin* self_17, int32_t level_18, ::BareRuby::aot::Bus_1* bus_19) {
  self_17->level = ::BareRuby::Nilable<int32_t>{true, level_18};
  self_17->bus = bus_19;
}
::BareRuby::Nilable<int32_t> level_6(::BareRuby::aot::Board::Pin* self_20) {
  return self_20->level;
}
::BareRuby::aot::Board::Pin* maybe_7(::BareRuby::aot::Object* self_21, ::BareRuby::aot::Board::Pin* pin_22, bool c_23) {
  if (c_23) {
    return pin_22;
  } else {
    return nullptr;
  }
}
}

int main() {
  ::BareRuby::aot::Object main_object{};
  {
    ::BareRuby::aot::Object* self_24{&main_object};
    ::BareRuby::aot::Board::Pin* pin_25{};
    ::BareRuby::Nilable<int32_t> arg_28{};
    ::BareRuby::aot::Board::Pin* arg_29{};
    ::BareRuby::aot::Bus_1 region_30{};
    ::BareRuby::aot::Board::Pin region_31{};
    ::BareRuby::aot::Board::Pin* arg_32{};
    ::BareRuby::aot::Board::Pin* arg_33{};
    ::BareRuby::aot::Board::Pin* arg_34{};
    ::BareRuby::aot::Board::Pin* arg_35{};
    ::BareRuby::aot::Board::Pin* arg_36{};
    ::BareRuby::aot::Board::Pin region_26{};
    ::BareRuby::aot::Bus_1 region_27{};
    pin_25 = ::BareRuby::aot::new_3(&region_26, 3, ::BareRuby::aot::new_2(&region_27, 1));
    ::BareRuby::Board::Pin::raise_level(pin_25, 4);
    (arg_28 = ::BareRuby::aot::level_6(pin_25), (arg_28.present ? static_cast<void>(::BareRuby::Object::show(arg_28.value)) : std::terminate()));
    ::BareRuby::Object::show((arg_29 = pin_25, arg_32 = ::BareRuby::aot::new_3(&region_31, 5, ::BareRuby::aot::new_2(&region_30, 2)), ::BareRuby::Board::Pin::sum(arg_29, arg_32)));
    ::BareRuby::Object::show((arg_33 = pin_25, arg_34 = ::BareRuby::aot::maybe_7(self_24, pin_25, true), (arg_34 != nullptr ? ::BareRuby::Board::Pin::sum(arg_33, arg_34) : ::BareRuby::Board::Pin::sum_nil(arg_33))));
    ::BareRuby::Object::show((arg_35 = pin_25, arg_36 = ::BareRuby::aot::maybe_7(self_24, pin_25, false), (arg_36 != nullptr ? ::BareRuby::Board::Pin::sum(arg_35, arg_36) : ::BareRuby::Board::Pin::sum_nil(arg_35))));
  }
}
